# ---------------------------------------------------------------------------
# SQS — Fila de resultados processados (destino da Lambda processor)
# ---------------------------------------------------------------------------

resource "aws_sqs_queue" "results_dlq" {
  name                      = "${var.project_name}-results-dlq-${var.environment}"
  message_retention_seconds = 1209600 # 14 dias
}

resource "aws_sqs_queue" "results" {
  name                       = "${var.project_name}-results-${var.environment}"
  visibility_timeout_seconds = 30
  message_retention_seconds  = 86400 # 1 dia

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.results_dlq.arn
    maxReceiveCount     = 3
  })
}

# Política que permite a Lambda processor enviar mensagens
resource "aws_sqs_queue_policy" "results" {
  queue_url = aws_sqs_queue.results.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { AWS = aws_iam_role.processor_role.arn }
        Action    = "sqs:SendMessage"
        Resource  = aws_sqs_queue.results.arn
      }
    ]
  })
}

# ---------------------------------------------------------------------------
# SQS — Event Source Mapping: fila results → Lambda notifier
# ---------------------------------------------------------------------------

# BUG 4: Lambda notifier tem timeout de 3s mas o processamento leva ~10s
# O SQS visibility timeout (30s) é maior que o Lambda timeout (3s),
# causando reprocessamento infinito das mensagens
resource "aws_lambda_event_source_mapping" "sqs_to_notifier" {
  event_source_arn = aws_sqs_queue.results.arn
  function_name    = aws_lambda_function.notifier.arn
  batch_size       = 5
  enabled          = true
}
