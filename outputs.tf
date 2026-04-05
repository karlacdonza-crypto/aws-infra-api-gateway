##############################################
# API Gateway Outputs
##############################################

output "api_gateway_id" {
  description = "ID of the API Gateway"
  value       = var.api_protocol_type == "REST" ? aws_api_gateway_rest_api.this[0].id : aws_apigatewayv2_api.this[0].id
}

output "api_gateway_arn" {
  description = "ARN of the API Gateway"
  value       = var.api_protocol_type == "REST" ? aws_api_gateway_rest_api.this[0].arn : aws_apigatewayv2_api.this[0].arn
}

output "api_gateway_execution_arn" {
  description = "Execution ARN of the API Gateway"
  value       = var.api_protocol_type == "REST" ? aws_api_gateway_rest_api.this[0].execution_arn : aws_apigatewayv2_api.this[0].execution_arn
}

output "api_gateway_invoke_url" {
  description = "Invoke URL of the API Gateway stage"
  value       = var.api_protocol_type == "REST" ? aws_api_gateway_stage.this[0].invoke_url : aws_apigatewayv2_stage.this[0].invoke_url
}

output "stage_name" {
  description = "Name of the deployed stage"
  value       = var.stage_name
}

##############################################
# Custom Domain Outputs
##############################################

output "custom_domain_name" {
  description = "Custom domain name configured for the API Gateway"
  value       = var.domain_name
}

output "custom_domain_url" {
  description = "Full URL of the API via custom domain"
  value       = "https://${var.domain_name}${var.base_path != "" ? "/${var.base_path}" : ""}"
}

output "acm_certificate_arn" {
  description = "ARN of the ACM certificate"
  value       = aws_acm_certificate.api.arn
}

output "api_gateway_domain_target" {
  description = "Target domain name for DNS (CloudFront or Regional)"
  value = var.api_protocol_type == "REST" ? (
    var.endpoint_type == "REGIONAL" ? aws_api_gateway_domain_name.this[0].regional_domain_name : aws_api_gateway_domain_name.this[0].cloudfront_domain_name
    ) : (
    aws_apigatewayv2_domain_name.this[0].domain_name_configuration[0].target_domain_name
  )
}

##############################################
# Lambda Authorizer Outputs
##############################################

output "lambda_authorizer_arn" {
  description = "ARN of the Lambda authorizer function"
  value       = aws_lambda_function.authorizer.arn
}

output "lambda_authorizer_function_name" {
  description = "Name of the Lambda authorizer function"
  value       = aws_lambda_function.authorizer.function_name
}

output "lambda_authorizer_invoke_arn" {
  description = "Invoke ARN of the Lambda authorizer function"
  value       = aws_lambda_function.authorizer.invoke_arn
}

output "lambda_authorizer_role_arn" {
  description = "ARN of the IAM role used by the Lambda authorizer"
  value       = aws_iam_role.lambda_authorizer.arn
}

##############################################
# CloudWatch Outputs
##############################################

output "cloudwatch_log_group_name" {
  description = "Name of the CloudWatch log group for API Gateway access logs"
  value       = var.api_protocol_type == "REST" ? aws_cloudwatch_log_group.api_gateway[0].name : aws_cloudwatch_log_group.api_gateway_v2[0].name
}

output "cloudwatch_log_group_arn" {
  description = "ARN of the CloudWatch log group"
  value       = var.api_protocol_type == "REST" ? aws_cloudwatch_log_group.api_gateway[0].arn : aws_cloudwatch_log_group.api_gateway_v2[0].arn
}
