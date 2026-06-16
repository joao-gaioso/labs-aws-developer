output "s3_bucket_name" {
  description = "Bucket de eventos (input da Lambda processor)"
  value       = aws_s3_bucket.events.bucket
}

output "processor_function_name" {
  description = "Nome da Lambda processor"
  value       = aws_lambda_function.processor.function_name
}

output "notifier_function_name" {
  description = "Nome da Lambda notifier"
  value       = aws_lambda_function.notifier.function_name
}

output "results_queue_url" {
  description = "URL da fila SQS de resultados"
  value       = aws_sqs_queue.results.url
}

output "results_dlq_url" {
  description = "URL da Dead Letter Queue"
  value       = aws_sqs_queue.results_dlq.url
}

output "processor_log_group" {
  description = "Log group da Lambda processor"
  value       = aws_cloudwatch_log_group.processor.name
}

output "notifier_log_group" {
  description = "Log group da Lambda notifier"
  value       = aws_cloudwatch_log_group.notifier.name
}

output "upload_test_event_command" {
  description = "Comando para fazer upload de um evento de teste"
  value       = "aws s3 cp ../events/order_event.json s3://${aws_s3_bucket.events.bucket}/incoming/order_event.json"
}

output "watch_processor_logs" {
  description = "Comando para acompanhar logs da Lambda processor"
  value       = "aws logs tail ${aws_cloudwatch_log_group.processor.name} --follow"
}

output "watch_notifier_logs" {
  description = "Comando para acompanhar logs da Lambda notifier"
  value       = "aws logs tail ${aws_cloudwatch_log_group.notifier.name} --follow"
}

output "check_dlq_command" {
  description = "Comando para verificar mensagens na DLQ"
  value       = "aws sqs get-queue-attributes --queue-url ${aws_sqs_queue.results_dlq.url} --attribute-names ApproximateNumberOfMessages"
}
