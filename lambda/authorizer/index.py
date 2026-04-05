"""
Lambda Authorizer for API Gateway.

This function validates Bearer tokens from the Authorization header
and returns an IAM policy that allows or denies access to the API.

Supported authentication methods:
- JWT token validation (configure TOKEN_SECRET environment variable)
- Static token validation (configure VALID_TOKENS environment variable)

Environment Variables:
    TOKEN_SECRET: Secret key used to validate JWT tokens (HS256 algorithm).
    VALID_TOKENS: Comma-separated list of valid static tokens (for development/testing).
    LOG_LEVEL: Logging level (default: INFO).
"""

import json
import logging
import os

logger = logging.getLogger()
logger.setLevel(os.environ.get("LOG_LEVEL", "INFO"))


def handler(event, context):
    """
    Lambda authorizer handler.

    Validates the incoming token and returns an IAM policy document
    that either allows or denies access to the requested API resource.

    Args:
        event: API Gateway authorizer event containing the authorization token.
        context: Lambda execution context.

    Returns:
        dict: IAM policy document with Allow or Deny effect.

    Raises:
        Exception: Raises 'Unauthorized' to return a 401 response when
                   the token is missing or the prefix is invalid.
    """
    logger.info("Authorizer event received: requestId=%s", context.aws_request_id)

    token = event.get("authorizationToken", "")
    method_arn = event.get("methodArn", "")

    if not token:
        logger.warning("No authorization token provided")
        raise Exception("Unauthorized")

    # Extract the token value (remove "Bearer " prefix)
    token_parts = token.split(" ")
    if len(token_parts) != 2 or token_parts[0].lower() != "bearer":
        logger.warning("Invalid token format - expected 'Bearer <token>'")
        raise Exception("Unauthorized")

    token_value = token_parts[1]

    # Validate the token
    is_valid, principal_id, additional_context = validate_token(token_value)

    if is_valid:
        logger.info("Token validated successfully for principal: %s", principal_id)
        return generate_policy(principal_id, "Allow", method_arn, additional_context)
    else:
        logger.warning("Token validation failed")
        return generate_policy("unauthorized", "Deny", method_arn)


def validate_token(token_value):
    """
    Validate the provided token.

    Supports two validation methods:
    1. JWT validation using TOKEN_SECRET (recommended for production)
    2. Static token validation using VALID_TOKENS (for development/testing)

    Args:
        token_value: The raw token string to validate.

    Returns:
        tuple: (is_valid: bool, principal_id: str, context: dict)
    """
    # Method 1: JWT token validation
    token_secret = os.environ.get("TOKEN_SECRET")
    if token_secret:
        return validate_jwt_token(token_value, token_secret)

    # Method 2: Static token validation (for development/testing)
    valid_tokens = os.environ.get("VALID_TOKENS", "")
    if valid_tokens:
        return validate_static_token(token_value, valid_tokens)

    logger.error("No validation method configured. Set TOKEN_SECRET or VALID_TOKENS.")
    return False, "unknown", {}


def validate_jwt_token(token_value, secret):
    """
    Validate a JWT token using the HS256 algorithm.

    Decodes and verifies the JWT signature and extracts claims
    to build the authorization context.

    Args:
        token_value: The JWT token string.
        secret: The secret key for HS256 verification.

    Returns:
        tuple: (is_valid: bool, principal_id: str, context: dict)
    """
    try:
        # Decode JWT token (HS256)
        # Using manual decode to avoid external dependencies
        import base64
        import hashlib
        import hmac

        parts = token_value.split(".")
        if len(parts) != 3:
            logger.warning("Invalid JWT format - expected 3 parts")
            return False, "unknown", {}

        # Decode header and payload
        def decode_base64(data):
            padding = 4 - len(data) % 4
            if padding != 4:
                data += "=" * padding
            return base64.urlsafe_b64decode(data)

        header = json.loads(decode_base64(parts[0]))
        payload = json.loads(decode_base64(parts[1]))

        # Verify algorithm
        if header.get("alg") != "HS256":
            logger.warning("Unsupported JWT algorithm: %s", header.get("alg"))
            return False, "unknown", {}

        # Verify signature
        signing_input = f"{parts[0]}.{parts[1]}".encode("utf-8")
        expected_signature = base64.urlsafe_b64encode(
            hmac.new(secret.encode("utf-8"), signing_input, hashlib.sha256).digest()
        ).rstrip(b"=").decode("utf-8")

        if not hmac.compare_digest(expected_signature, parts[2]):
            logger.warning("Invalid JWT signature")
            return False, "unknown", {}

        # Check expiration
        import time

        exp = payload.get("exp")
        if exp and time.time() > exp:
            logger.warning("JWT token has expired")
            return False, "unknown", {}

        principal_id = payload.get("sub", payload.get("client_id", "user"))
        context = {
            "sub": str(payload.get("sub", "")),
            "scope": str(payload.get("scope", "")),
            "client_id": str(payload.get("client_id", "")),
        }

        return True, principal_id, context

    except Exception as e:
        logger.error("JWT validation error: %s", str(e))
        return False, "unknown", {}


def validate_static_token(token_value, valid_tokens_str):
    """
    Validate a token against a list of static tokens.

    This method is intended for development and testing environments only.
    For production, use JWT validation via TOKEN_SECRET.

    Args:
        token_value: The token string to validate.
        valid_tokens_str: Comma-separated string of valid tokens.

    Returns:
        tuple: (is_valid: bool, principal_id: str, context: dict)
    """
    valid_tokens = [t.strip() for t in valid_tokens_str.split(",")]
    if token_value in valid_tokens:
        return True, "static-user", {"auth_method": "static_token"}
    return False, "unknown", {}


def generate_policy(principal_id, effect, method_arn, context=None):
    """
    Generate an IAM policy document for API Gateway authorization.

    Creates a policy that allows or denies access to all methods
    on the API Gateway, derived from the incoming method ARN.

    Args:
        principal_id: The principal user identifier.
        effect: Either 'Allow' or 'Deny'.
        method_arn: The ARN of the API Gateway method being invoked.
        context: Optional dict of key-value pairs passed to the integration.

    Returns:
        dict: IAM policy document with the specified effect.
    """
    # Build the resource ARN to cover all methods in the API
    arn_parts = method_arn.split(":")
    api_gateway_arn = arn_parts[5].split("/")
    resource_arn = (
        f"arn:aws:execute-api:{arn_parts[3]}:{arn_parts[4]}:"
        f"{api_gateway_arn[0]}/*"
    )

    policy = {
        "principalId": principal_id,
        "policyDocument": {
            "Version": "2012-10-17",
            "Statement": [
                {
                    "Action": "execute-api:Invoke",
                    "Effect": effect,
                    "Resource": resource_arn,
                }
            ],
        },
    }

    if context:
        # API Gateway context values must be strings, numbers, or booleans
        policy["context"] = {
            k: str(v) for k, v in context.items() if v is not None
        }

    return policy
