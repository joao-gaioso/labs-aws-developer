# ---------------------------------------------------------------------------
# S3 — Bucket de eventos (input da Lambda processor)
# ---------------------------------------------------------------------------

resource "aws_s3_bucket" "events" {
  bucket        = "${var.project_name}-events-${data.aws_caller_identity.current.account_id}-${var.environment}"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "events" {
  bucket = aws_s3_bucket.events.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "events" {
  bucket = aws_s3_bucket.events.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "events" {
  bucket = aws_s3_bucket.events.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Notificação S3 → Lambda processor
# BUG 3: permissão faltando para S3 invocar a Lambda (ver lambda.tf)
resource "aws_s3_bucket_notification" "events" {
  bucket = aws_s3_bucket.events.id

  lambda_function {
    lambda_function_arn = aws_lambda_function.processor.arn
    events              = ["s3:ObjectCreated:*"]
    filter_prefix       = "incoming/"
    filter_suffix       = ".json"
  }

  depends_on = [aws_lambda_permission.s3_invoke_processor]
}
