##############################################
# REST API Gateway
##############################################

resource "aws_api_gateway_rest_api" "this" {
  count = var.api_protocol_type == "REST" ? 1 : 0

  name        = "${var.project_name}-${var.environment}-${var.api_name}"
  description = var.api_description

  endpoint_configuration {
    types = [var.endpoint_type]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-${var.api_name}"
  }
}

# Example root resource method (GET /) - placeholder for health check
resource "aws_api_gateway_method" "root_get" {
  count = var.api_protocol_type == "REST" ? 1 : 0

  rest_api_id   = aws_api_gateway_rest_api.this[0].id
  resource_id   = aws_api_gateway_rest_api.this[0].root_resource_id
  http_method   = "GET"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "root_get_mock" {
  count = var.api_protocol_type == "REST" ? 1 : 0

  rest_api_id = aws_api_gateway_rest_api.this[0].id
  resource_id = aws_api_gateway_rest_api.this[0].root_resource_id
  http_method = aws_api_gateway_method.root_get[0].http_method
  type        = "MOCK"

  request_templates = {
    "application/json" = jsonencode({ statusCode = 200 })
  }
}

resource "aws_api_gateway_method_response" "root_get_200" {
  count = var.api_protocol_type == "REST" ? 1 : 0

  rest_api_id = aws_api_gateway_rest_api.this[0].id
  resource_id = aws_api_gateway_rest_api.this[0].root_resource_id
  http_method = aws_api_gateway_method.root_get[0].http_method
  status_code = "200"

  response_models = {
    "application/json" = "Empty"
  }
}

resource "aws_api_gateway_integration_response" "root_get_200" {
  count = var.api_protocol_type == "REST" ? 1 : 0

  rest_api_id = aws_api_gateway_rest_api.this[0].id
  resource_id = aws_api_gateway_rest_api.this[0].root_resource_id
  http_method = aws_api_gateway_method.root_get[0].http_method
  status_code = aws_api_gateway_method_response.root_get_200[0].status_code

  response_templates = {
    "application/json" = jsonencode({
      message = "API Gateway is healthy"
      status  = "ok"
    })
  }
}

# Deployment
resource "aws_api_gateway_deployment" "this" {
  count = var.api_protocol_type == "REST" ? 1 : 0

  rest_api_id = aws_api_gateway_rest_api.this[0].id

  triggers = {
    redeployment = sha1(jsonencode([
      aws_api_gateway_method.root_get[0],
      aws_api_gateway_integration.root_get_mock[0],
      aws_api_gateway_method_response.root_get_200[0],
      aws_api_gateway_integration_response.root_get_200[0],
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Stage
resource "aws_api_gateway_stage" "this" {
  count = var.api_protocol_type == "REST" ? 1 : 0

  deployment_id = aws_api_gateway_deployment.this[0].id
  rest_api_id   = aws_api_gateway_rest_api.this[0].id
  stage_name    = var.stage_name

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api_gateway[0].arn
    format = jsonencode({
      requestId      = "$context.requestId"
      ip             = "$context.identity.sourceIp"
      caller         = "$context.identity.caller"
      user           = "$context.identity.user"
      requestTime    = "$context.requestTime"
      httpMethod     = "$context.httpMethod"
      resourcePath   = "$context.resourcePath"
      status         = "$context.status"
      protocol       = "$context.protocol"
      responseLength = "$context.responseLength"
    })
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-${var.stage_name}"
  }
}

# Method Settings (throttling)
resource "aws_api_gateway_method_settings" "this" {
  count = var.api_protocol_type == "REST" ? 1 : 0

  rest_api_id = aws_api_gateway_rest_api.this[0].id
  stage_name  = aws_api_gateway_stage.this[0].stage_name
  method_path = "*/*"

  settings {
    throttling_rate_limit  = var.throttling_rate_limit
    throttling_burst_limit = var.throttling_burst_limit
    logging_level          = "INFO"
    metrics_enabled        = true
    data_trace_enabled     = false
  }
}

##############################################
# HTTP API Gateway (API Gateway v2)
##############################################

resource "aws_apigatewayv2_api" "this" {
  count = var.api_protocol_type == "HTTP" ? 1 : 0

  name          = "${var.project_name}-${var.environment}-${var.api_name}"
  description   = var.api_description
  protocol_type = "HTTP"

  tags = {
    Name = "${var.project_name}-${var.environment}-${var.api_name}"
  }
}

resource "aws_apigatewayv2_stage" "this" {
  count = var.api_protocol_type == "HTTP" ? 1 : 0

  api_id      = aws_apigatewayv2_api.this[0].id
  name        = var.stage_name
  auto_deploy = true

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api_gateway_v2[0].arn
    format = jsonencode({
      requestId        = "$context.requestId"
      ip               = "$context.identity.sourceIp"
      requestTime      = "$context.requestTime"
      httpMethod       = "$context.httpMethod"
      routeKey         = "$context.routeKey"
      status           = "$context.status"
      protocol         = "$context.protocol"
      responseLength   = "$context.responseLength"
      integrationError = "$context.integrationErrorMessage"
    })
  }

  default_route_settings {
    throttling_rate_limit  = var.throttling_rate_limit
    throttling_burst_limit = var.throttling_burst_limit
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-${var.stage_name}"
  }
}

##############################################
# CloudWatch Log Groups
##############################################

resource "aws_cloudwatch_log_group" "api_gateway" {
  count = var.api_protocol_type == "REST" ? 1 : 0

  name              = "/aws/apigateway/${var.project_name}-${var.environment}-${var.api_name}"
  retention_in_days = var.access_log_retention_days

  tags = {
    Name = "${var.project_name}-${var.environment}-api-gateway-logs"
  }
}

resource "aws_cloudwatch_log_group" "api_gateway_v2" {
  count = var.api_protocol_type == "HTTP" ? 1 : 0

  name              = "/aws/apigateway/${var.project_name}-${var.environment}-${var.api_name}-v2"
  retention_in_days = var.access_log_retention_days

  tags = {
    Name = "${var.project_name}-${var.environment}-api-gateway-v2-logs"
  }
}

##############################################
# IAM Role for API Gateway CloudWatch Logging
##############################################

resource "aws_iam_role" "api_gateway_cloudwatch" {
  name = "${var.project_name}-${var.environment}-apigw-cloudwatch-role"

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
    Name = "${var.project_name}-${var.environment}-apigw-cloudwatch-role"
  }
}

resource "aws_iam_role_policy_attachment" "api_gateway_cloudwatch" {
  role       = aws_iam_role.api_gateway_cloudwatch.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonAPIGatewayPushToCloudWatchLogs"
}

resource "aws_api_gateway_account" "this" {
  cloudwatch_role_arn = aws_iam_role.api_gateway_cloudwatch.arn
}
