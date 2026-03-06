##############################################
# ACM Certificate
##############################################

# Certificate for the custom domain
# For EDGE endpoints, the certificate MUST be in us-east-1
# For REGIONAL endpoints, the certificate should be in the same region as the API
resource "aws_acm_certificate" "api" {
  provider = aws.us_east_1

  domain_name       = var.domain_name
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-api-cert"
  }
}

# DNS validation records
resource "aws_route53_record" "cert_validation" {
  for_each = {
    for dvo in aws_acm_certificate.api.domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  }

  zone_id         = var.hosted_zone_id
  name            = each.value.name
  type            = each.value.type
  ttl             = 60
  records         = [each.value.record]
  allow_overwrite = true
}

# Wait for certificate validation
resource "aws_acm_certificate_validation" "api" {
  provider = aws.us_east_1

  certificate_arn         = aws_acm_certificate.api.arn
  validation_record_fqdns = [for record in aws_route53_record.cert_validation : record.fqdn]
}

##############################################
# Custom Domain - REST API
##############################################

resource "aws_api_gateway_domain_name" "this" {
  count = var.api_protocol_type == "REST" ? 1 : 0

  domain_name              = var.domain_name
  regional_certificate_arn = var.endpoint_type == "REGIONAL" ? aws_acm_certificate_validation.api.certificate_arn : null
  certificate_arn          = var.endpoint_type == "EDGE" ? aws_acm_certificate_validation.api.certificate_arn : null

  dynamic "endpoint_configuration" {
    for_each = var.endpoint_type == "REGIONAL" ? [1] : []
    content {
      types = ["REGIONAL"]
    }
  }

  dynamic "endpoint_configuration" {
    for_each = var.endpoint_type == "EDGE" ? [1] : []
    content {
      types = ["EDGE"]
    }
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-${var.domain_name}"
  }

  depends_on = [aws_acm_certificate_validation.api]
}

# Base path mapping for REST API
resource "aws_api_gateway_base_path_mapping" "this" {
  count = var.api_protocol_type == "REST" ? 1 : 0

  api_id      = aws_api_gateway_rest_api.this[0].id
  stage_name  = aws_api_gateway_stage.this[0].stage_name
  domain_name = aws_api_gateway_domain_name.this[0].domain_name
  base_path   = var.base_path != "" ? var.base_path : null
}

##############################################
# Custom Domain - HTTP API (API Gateway v2)
##############################################

resource "aws_apigatewayv2_domain_name" "this" {
  count = var.api_protocol_type == "HTTP" ? 1 : 0

  domain_name = var.domain_name

  domain_name_configuration {
    certificate_arn = aws_acm_certificate_validation.api.certificate_arn
    endpoint_type   = "REGIONAL"
    security_policy = "TLS_1_2"
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-${var.domain_name}"
  }

  depends_on = [aws_acm_certificate_validation.api]
}

# API mapping for HTTP API
resource "aws_apigatewayv2_api_mapping" "this" {
  count = var.api_protocol_type == "HTTP" ? 1 : 0

  api_id          = aws_apigatewayv2_api.this[0].id
  domain_name     = aws_apigatewayv2_domain_name.this[0].id
  stage           = aws_apigatewayv2_stage.this[0].id
  api_mapping_key = var.base_path != "" ? var.base_path : null
}

##############################################
# Route53 DNS Record
##############################################

# DNS record pointing to the API Gateway custom domain
resource "aws_route53_record" "api" {
  zone_id = var.hosted_zone_id
  name    = var.domain_name
  type    = "A"

  alias {
    # REST API - REGIONAL
    name = var.api_protocol_type == "REST" ? (
      var.endpoint_type == "REGIONAL" ? aws_api_gateway_domain_name.this[0].regional_domain_name : aws_api_gateway_domain_name.this[0].cloudfront_domain_name
      ) : (
      aws_apigatewayv2_domain_name.this[0].domain_name_configuration[0].target_domain_name
    )
    zone_id = var.api_protocol_type == "REST" ? (
      var.endpoint_type == "REGIONAL" ? aws_api_gateway_domain_name.this[0].regional_zone_id : aws_api_gateway_domain_name.this[0].cloudfront_zone_id
      ) : (
      aws_apigatewayv2_domain_name.this[0].domain_name_configuration[0].hosted_zone_id
    )
    evaluate_target_health = true
  }
}
