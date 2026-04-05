##############################################
# Lambda Authorizer - Package
##############################################

data "archive_file" "authorizer" {
  type        = "zip"
  source_dir  = "${path.module}/lambda/authorizer"
  output_path = "${path.module}/.build/authorizer.zip"
}

##############################################
# Lambda Authorizer - IAM Role
##############################################

resource "aws_iam_role" "lambda_authorizer" {
  name = "${var.project_name}-${var.environment}-lambda-authorizer-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-${var.environment}-lambda-authorizer-role"
  }
}

resource "aws_iam_role_policy_attachment" "lambda_authorizer_basic" {
  role       = aws_iam_role.lambda_authorizer.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

##############################################
# Lambda Authorizer - CloudWatch Log Group
##############################################

resource "aws_cloudwatch_log_group" "lambda_authorizer" {
  name              = "/aws/lambda/${var.project_name}-${var.environment}-authorizer"
  retention_in_days = var.access_log_retention_days

  tags = {
    Name = "${var.project_name}-${var.environment}-authorizer-logs"
  }
}

##############################################
# Lambda Authorizer - Function
##############################################

resource "aws_lambda_function" "authorizer" {
  function_name    = "${var.project_name}-${var.environment}-authorizer"
  description      = "Lambda authorizer for API Gateway - ${var.project_name}"
  role             = aws_iam_role.lambda_authorizer.arn
  handler          = "index.handler"
  runtime          = "python3.12"
  timeout          = var.authorizer_lambda_timeout
  memory_size      = var.authorizer_lambda_memory
  filename         = data.archive_file.authorizer.output_path
  source_code_hash = data.archive_file.authorizer.output_base64sha256

  environment {
    variables = var.authorizer_environment_variables
  }

  depends_on = [
    aws_cloudwatch_log_group.lambda_authorizer,
    aws_iam_role_policy_attachment.lambda_authorizer_basic,
  ]

  tags = {
    Name = "${var.project_name}-${var.environment}-authorizer"
  }
}

##############################################
# IAM Role - API Gateway invoke Lambda
##############################################

resource "aws_iam_role" "api_gateway_authorizer" {
  name = "${var.project_name}-${var.environment}-apigw-authorizer-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "apigateway.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-${var.environment}-apigw-authorizer-role"
  }
}

resource "aws_iam_role_policy" "api_gateway_invoke_authorizer" {
  name = "${var.project_name}-${var.environment}-apigw-invoke-authorizer"
  role = aws_iam_role.api_gateway_authorizer.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "lambda:InvokeFunction"
        Resource = aws_lambda_function.authorizer.arn
      }
    ]
  })
}

##############################################
# Lambda Permission - Allow API Gateway
##############################################

resource "aws_lambda_permission" "api_gateway_authorizer" {
  count = var.api_protocol_type == "REST" ? 1 : 0

  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.authorizer.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.this[0].execution_arn}/*"
}

resource "aws_lambda_permission" "api_gateway_v2_authorizer" {
  count = var.api_protocol_type == "HTTP" ? 1 : 0

  statement_id  = "AllowAPIGatewayV2Invoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.authorizer.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.this[0].execution_arn}/*"
}

##############################################
# API Gateway v2 (HTTP) Authorizer
##############################################

resource "aws_apigatewayv2_authorizer" "lambda" {
  count = var.api_protocol_type == "HTTP" ? 1 : 0

  api_id                            = aws_apigatewayv2_api.this[0].id
  authorizer_type                   = "REQUEST"
  authorizer_uri                    = aws_lambda_function.authorizer.invoke_arn
  authorizer_credentials_arn        = aws_iam_role.api_gateway_authorizer.arn
  authorizer_payload_format_version = "2.0"
  name                              = "${var.project_name}-${var.environment}-lambda-authorizer"
  authorizer_result_ttl_in_seconds  = var.authorizer_ttl_seconds
  identity_sources                  = ["$request.header.Authorization"]
}
