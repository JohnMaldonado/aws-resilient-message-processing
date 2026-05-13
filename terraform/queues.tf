# ------------------------------------------------------------------
# STANDARD QUEUES
# DLQ must be created first — main queue references its ARN
# ------------------------------------------------------------------

resource "aws_sqs_queue" "dlq" {
  name                       = "${local.prefix}-failed-messages"
  message_retention_seconds  = 1209600 # 14 days
  visibility_timeout_seconds = var.visibility_timeout
  tags                       = local.common_tags
}

resource "aws_sqs_queue" "main_queue" {
  name                       = "${local.prefix}-main-queue"
  visibility_timeout_seconds = var.visibility_timeout
  message_retention_seconds  = 86400 # 1 day
  tags                       = local.common_tags

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq.arn
    maxReceiveCount     = var.max_receive_count
  })
}

# ------------------------------------------------------------------
# FIFO QUEUES — Ordered + content-based deduplication
# Same pattern: FIFO DLQ first, then FIFO main queue
# ------------------------------------------------------------------

resource "aws_sqs_queue" "dlq_fifo" {
  name                        = "${local.prefix}-failed-messages.fifo"
  fifo_queue                  = true
  content_based_deduplication = true
  message_retention_seconds   = 1209600
  visibility_timeout_seconds  = var.visibility_timeout
  tags                        = local.common_tags
}

resource "aws_sqs_queue" "main_queue_fifo" {
  name                        = "${local.prefix}-main-queue.fifo"
  fifo_queue                  = true
  content_based_deduplication = true
  visibility_timeout_seconds  = var.visibility_timeout
  message_retention_seconds   = 86400
  tags                        = local.common_tags

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq_fifo.arn
    maxReceiveCount     = var.max_receive_count
  })
}
