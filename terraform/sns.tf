# ------------------------------------------------------------------
# SNS Topic — DLQ monitor publishes here when messages arrive in DLQ
# ------------------------------------------------------------------
resource "aws_sns_topic" "dlq_alerts" {
  name = "${local.prefix}-dlq-alerts"
  tags = local.common_tags
}

# Optional email subscription — only created if alert_email is set
resource "aws_sns_topic_subscription" "email_alert" {
  count     = var.alert_email != "" ? 1 : 0
  topic_arn = aws_sns_topic.dlq_alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}
