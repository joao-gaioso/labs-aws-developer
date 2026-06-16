data "aws_caller_identity" "current" {}

# ===========================================================================
# IAM — Lambda processor
# ===========================================================================

resource "aws_iam_role" "processor_role" {
  name = "${var.project_name}-processor-role-${var.environment}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "processor_basic" {
  role       = aws_iam_role.processor_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# BUG 1: política de S3 com permissão ERRADA — usa s3:PutObject em vez de s3:GetObject
# A Lambda processor precisa LER o arquivo que chegou no bucket, não escrever
resource "aws_iam_role_policy" "processor_s3" {
  name = "${var.project_name}-processor-s3-${var.environment}"
  role = aws_iam_role.processor_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "S3Access"
        Effect = "Allow"
        Action = [
          "s3:PutObject", # ← BUG: deveria ser s3:GetObject
          "s3:ListBucket",
        ]
        Resource = [
          aws_s3_bucket.events.arn,
          "${aws_s3_bucket.events.arn}/*",
        ]
      }
    ]
  })
}

# BUG 2: permissão de SQS AUSENTE — a Lambda processor precisa enviar mensagens
# para a fila results, mas não há nenhuma policy de SQS no role
# (a policy aws_sqs_queue_policy no sqs.tf não é suficiente — a Lambda
#  também precisa da permissão no seu próprio IAM role)

# BUG 5: permissão de SSM AUSENTE — a Lambda notifier lê parâmetros do SSM
# mas não há policy de SSM no role dela (ver abaixo)

# ===========================================================================
# IAM — Lambda notifier
# ===========================================================================

resource "aws_iam_role" "notifier_role" {
  name = "${var.project_name}-notifier-role-${var.environment}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "notifier_basic" {
  role       = aws_iam_role.notifier_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# Permissão para consumir mensagens da fila SQS
resource "aws_iam_role_policy" "notifier_sqs" {
  name = "${var.project_name}-notifier-sqs-${var.environment}"
  role = aws_iam_role.notifier_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "SQSConsume"
        Effect = "Allow"
        Action = [
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:GetQueueAttributes",
        ]
        Resource = aws_sqs_queue.results.arn
      }
    ]
  })
}

# BUG 5: policy de SSM ausente — descomente para corrigir
# resource "aws_iam_role_policy" "notifier_ssm" {
#   name = "${var.project_name}-notifier-ssm-${var.environment}"
#   role = aws_iam_role.notifier_role.id
#
#   policy = jsonencode({
#     Version = "2012-10-17"
#     Statement = [
#       {
#         Sid    = "SSMRead"
#         Effect = "Allow"
#         Action = [
#           "ssm:GetParameter",
#           "ssm:GetParameters",
#         ]
#         Resource = [
#           aws_ssm_parameter.notification_endpoint.arn,
#           aws_ssm_parameter.max_retries.arn,
#         ]
#       }
#     ]
#   })
# }
