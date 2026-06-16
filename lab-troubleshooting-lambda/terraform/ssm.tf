# ---------------------------------------------------------------------------
# SSM Parameter Store — configurações da aplicação
# ---------------------------------------------------------------------------

resource "aws_ssm_parameter" "notification_endpoint" {
  name        = "/${var.project_name}/${var.environment}/notification_endpoint"
  description = "Endpoint para envio de notificações"
  type        = "SecureString"
  value       = "https://httpbin.org/post"
}

resource "aws_ssm_parameter" "max_retries" {
  name        = "/${var.project_name}/${var.environment}/max_retries"
  description = "Número máximo de tentativas de notificação"
  type        = "String"
  value       = "3"
}
