variable "aws_region" {
  description = "AWS region"
  type        = string
}

variable "alert_email" {
  description = "Email address for DLQ SNS alerts"
  type        = string
  default     = ""
}

variable "max_receive_count" {
  description = "Number of retries before message moves to DLQ"
  type        = number
  default     = 3
}

variable "visibility_timeout" {
  description = "Visibility timeout in seconds for SQS queues"
  type        = number
  default     = 30
}
