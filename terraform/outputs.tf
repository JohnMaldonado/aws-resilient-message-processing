output "main_queue_url" {
  description = "URL of the main SQS queue"
  value       = aws_sqs_queue.main_queue.url
}

output "main_queue_arn" {
  description = "ARN of the main SQS queue"
  value       = aws_sqs_queue.main_queue.arn
}

output "dlq_url" {
  description = "URL of the Dead Letter Queue"
  value       = aws_sqs_queue.dlq.url
}

output "dlq_arn" {
  description = "ARN of the Dead Letter Queue"
  value       = aws_sqs_queue.dlq.arn
}

output "sns_topic_arn" {
  description = "ARN of the DLQ alerts SNS topic"
  value       = aws_sns_topic.dlq_alerts.arn
}

output "lambda_processor_arn" {
  description = "ARN of the processor Lambda"
  value       = aws_lambda_function.processor.arn
}

output "lambda_dlq_monitor_arn" {
  description = "ARN of the DLQ monitor Lambda"
  value       = aws_lambda_function.dlq_monitor.arn
}

output "lambda_replay_arn" {
  description = "ARN of the replay Lambda"
  value       = aws_lambda_function.replay.arn
}

output "fifo_main_queue_url" {
  description = "URL of the FIFO main queue"
  value       = aws_sqs_queue.main_queue_fifo.url
}
