data "aws_region" "current" {}

# ---------------------------------------------------------------------------
# Empacotamento dos artefatos
# ---------------------------------------------------------------------------

data "archive_file" "processor" {
  type        = "zip"
  source_dir  = "${path.module}/../functions/processor"
  output_path = "${path.module}/../functions/processor.zip"
}

data "archive_file" "notifier" {
  type        = "zip"
  source_dir  = "${path.module}/../functions/notifier"
  output_path = "${path.module}/../functions/notifier.zip"
}

# ---------------------------------------------------------------------------
# CloudWatch Log Groups
# ---------------------------------------------------------------------------

resource "aws_cloudwatch_log_group" "processor" {
  name              = "/aws/lambda/${var.project_name}-processor-${var.environment}"
  retention_in_days = 7
}

resource "aws_cloudwatch_log_group" "notifier" {
  name              = "/aws/lambda/${var.project_name}-notifier-${var.environment}"
  retention_in_days = 7
}

# ---------------------------------------------------------------------------
# Lambda — processor
# Responsabilidade: lê arquivo JSON do S3, valida, envia resultado para SQS
# ---------------------------------------------------------------------------

resource "aws_lambda_function" "processor" {
  function_name    = "${var.project_name}-processor-${var.environment}"
  description      = "Processa eventos JSON do S3 e envia resultado para SQS"
  role             = aws_iam_role.processor_role.arn
  runtime          = "python3.12"
  handler          = "handler.lambda_handler"
  filename         = data.archive_file.processor.output_path
  source_code_hash = data.archive_file.processor.output_base64sha256

  # BUG 6: timeout de 3s é insuficiente — o processamento pode levar até 15s
  # dependendo do tamanho do arquivo JSON no S3
  timeout     = 3
  memory_size = 128

  environment {
    variables = {
      RESULTS_QUEUE_URL = aws_sqs_queue.results.url
      ENVIRONMENT       = var.environment
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.processor,
    aws_iam_role_policy_attachment.processor_basic,
  ]
}

# BUG 3: permissão para S3 invocar a Lambda está com source_arn ERRADO
# Usa o ARN do bucket sem o sufixo /* — o S3 precisa do ARN completo com /*
# para poder invocar a Lambda para qualquer objeto dentro do bucket
resource "aws_lambda_permission" "s3_invoke_processor" {
  statement_id  = "AllowS3Invoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.processor.function_name
  principal     = "s3.amazonaws.com"
  source_arn    = aws_s3_bucket.events.arn # ← BUG: deveria ser "${aws_s3_bucket.events.arn}/*"
}

# ---------------------------------------------------------------------------
# Lambda — notifier
# Responsabilidade: consome SQS, lê config do SSM, envia notificação HTTP
# ---------------------------------------------------------------------------

resource "aws_lambda_function" "notifier" {
  function_name    = "${var.project_name}-notifier-${var.environment}"
  description      = "Consome SQS e envia notificações para endpoint externo"
  role             = aws_iam_role.notifier_role.arn
  runtime          = "python3.12"
  handler          = "handler.lambda_handler"
  filename         = data.archive_file.notifier.output_path
  source_code_hash = data.archive_file.notifier.output_base64sha256

  # BUG 4: timeout menor que o tempo de processamento real (~10s)
  # Causa: mensagem volta para a fila antes da Lambda terminar
  # (SQS visibility timeout = 30s > Lambda timeout = 3s → loop infinito)
  timeout     = 3
  memory_size = 128

  environment {
    variables = {
      SSM_ENDPOINT_PARAM = "/${var.project_name}/${var.environment}/notification_endpoint"
      SSM_RETRIES_PARAM  = "/${var.project_name}/${var.environment}/max_retries"
      ENVIRONMENT        = var.environment
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.notifier,
    aws_iam_role_policy_attachment.notifier_basic,
  ]
}
