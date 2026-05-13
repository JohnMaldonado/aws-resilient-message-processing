# ------------------------------------------------------------------
# ZIP PACKAGES — archive_file hashes the source so Terraform
# detects code changes and redeploys automatically
# ------------------------------------------------------------------

data "archive_file" "processor_zip" {
  type        = "zip"
  source_dir  = "${path.module}/lambda/processor"
  output_path = "${path.module}/lambda/processor.zip"
}

data "archive_file" "dlq_monitor_zip" {
  type        = "zip"
  source_dir  = "${path.module}/lambda/dlq_monitor"
  output_path = "${path.module}/lambda/dlq_monitor.zip"
}

data "archive_file" "replay_zip" {
  type        = "zip"
  source_dir  = "${path.module}/lambda/replay"
  output_path = "${path.module}/lambda/replay.zip"
}

# ------------------------------------------------------------------
# LAMBDA 1: Message Processor (20% simulated failure)
# ------------------------------------------------------------------

resource "aws_lambda_function" "processor" {
  function_name    = "${local.prefix}-processor"
  role             = aws_iam_role.lambda_role.arn
  runtime          = "python3.12"
  handler          = "index.lambda_handler"
  filename         = data.archive_file.processor_zip.output_path
  source_code_hash = data.archive_file.processor_zip.output_base64sha256
  timeout          = 30
  memory_size      = 128
  description      = "SQS message processor — 20% simulated failure rate"
  tags             = local.common_tags
}

# Connect main queue → processor Lambda (batch_size=1 for accurate per-message retry)
resource "aws_lambda_event_source_mapping" "main_to_processor" {
  event_source_arn = aws_sqs_queue.main_queue.arn
  function_name    = aws_lambda_function.processor.arn
  batch_size       = 1
  enabled          = true
}

# ------------------------------------------------------------------
# LAMBDA 2: DLQ Monitor — triggers on DLQ arrival, sends SNS alert
# ------------------------------------------------------------------

resource "aws_lambda_function" "dlq_monitor" {
  function_name    = "${local.prefix}-dlq-monitor"
  role             = aws_iam_role.lambda_role.arn
  runtime          = "python3.12"
  handler          = "index.lambda_handler"
  filename         = data.archive_file.dlq_monitor_zip.output_path
  source_code_hash = data.archive_file.dlq_monitor_zip.output_base64sha256
  timeout          = 30
  memory_size      = 128
  description      = "Monitors DLQ, analyzes failures, sends SNS alert"
  tags             = local.common_tags

  environment {
    variables = {
      SNS_TOPIC_ARN = aws_sns_topic.dlq_alerts.arn
    }
  }
}

# Connect DLQ → monitor Lambda
resource "aws_lambda_event_source_mapping" "dlq_to_monitor" {
  event_source_arn = aws_sqs_queue.dlq.arn
  function_name    = aws_lambda_function.dlq_monitor.arn
  batch_size       = 1
  enabled          = true
}

# ------------------------------------------------------------------
# LAMBDA 3: Replay — invoked manually to drain DLQ → main queue
# ------------------------------------------------------------------

resource "aws_lambda_function" "replay" {
  function_name    = "${local.prefix}-replay"
  role             = aws_iam_role.lambda_role.arn
  runtime          = "python3.12"
  handler          = "index.lambda_handler"
  filename         = data.archive_file.replay_zip.output_path
  source_code_hash = data.archive_file.replay_zip.output_base64sha256
  timeout          = 300 # 5 min — may need to drain many messages
  memory_size      = 128
  description      = "Replays messages from DLQ back to main queue"
  tags             = local.common_tags

  environment {
    variables = {
      DLQ_URL        = aws_sqs_queue.dlq.url
      MAIN_QUEUE_URL = aws_sqs_queue.main_queue.url
    }
  }
}
