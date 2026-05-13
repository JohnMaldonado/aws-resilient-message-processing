# Architecture

## Problem

In distributed systems, message processing failures are inevitable — transient network errors, downstream service timeouts, or application bugs. Without a safety net, failed messages are silently dropped and the data is lost permanently.

This project implements the **Dead Letter Queue pattern** to ensure no message is ever lost. Every failure is captured, analyzed, alerted on, and made replayable.

## Components

### SQS Standard Queue — `jhon-main-queue`

The entry point for all messages. Two key settings control retry behavior:

- **VisibilityTimeout (30s):** When a Lambda picks up a message, it becomes invisible to all other consumers for 30 seconds. If the Lambda crashes or times out without deleting the message, it reappears automatically for another attempt.
- **MaxReceiveCount (3):** SQS tracks how many times each message has been received (picked up) without being deleted. When this counter hits 3, the redrive policy fires and moves the message to the DLQ.

### Dead Letter Queue — `jhon-failed-messages`

A standard SQS queue that acts as a quarantine for messages that exhausted all retries. Key properties:

- **MessageRetentionPeriod (14 days):** Messages stay available for investigation and replay.
- Messages are never lost — they wait until a human or automated process decides what to do.

### Lambda: `jhon-processor`

Reads from `jhon-main-queue` one message at a time (`batch_size=1`). On each invocation:

- Logs the attempt number and message body
- Simulates 20% failure rate using `random.random() < 0.20`
- On failure: raises an Exception — this is the signal SQS uses to keep the message and increment `ReceiveCount`
- On success: returns normally — SQS deletes the message

**Why batch_size=1?** With larger batches, a single exception fails the entire batch. All messages in the batch go back to the queue, even the ones that succeeded. Size 1 gives precise per-message retry tracking.

### Lambda: `jhon-dlq-monitor`

Triggered automatically when messages arrive in `jhon-failed-messages`. On each invocation:

- Extracts metadata: total attempts, time in queue before dying
- Logs structured data for CloudWatch Insights queries
- Publishes an SNS alert with full message details and remediation guidance

### SNS Topic — `jhon-dlq-alerts`

Receives alerts from `jhon-dlq-monitor`. Can fan out to:

- Email subscriptions
- Lambda functions
- SQS queues (for downstream processing)
- HTTP/HTTPS webhooks (Slack, PagerDuty)

### Lambda: `jhon-replay`

Invoked manually after the root cause is fixed. Reads messages from the DLQ in batches of 10, re-sends each to `jhon-main-queue`, and deletes it from the DLQ only after a successful send. Supports `dry_run` mode to preview without side effects.

### FIFO Queues — `jhon-main-queue.fifo` / `jhon-failed-messages.fifo`

Variant for use cases requiring:

- **Ordered delivery:** Messages processed in exact send order within a MessageGroup
- **Content-based deduplication:** SQS hashes the message body; identical messages within 5 minutes are automatically discarded — no extra code required

## Message Lifecycle

```
SENT → RECEIVED (attempt 1) → FAIL → invisible 30s → visible again
                             → RECEIVED (attempt 2) → FAIL → invisible 30s → visible again
                             → RECEIVED (attempt 3) → FAIL → REDRIVE → DLQ
                                                     → SUCCESS → DELETED
```

## Infrastructure as Code

All resources are managed by Terraform. Build order matters because resources reference each other's ARNs:

1. **IAM Role** — Lambda needs permissions before it can be created
2. **SNS Topic** — DLQ monitor needs the ARN at creation time
3. **DLQ** — Main queue needs the DLQ ARN for its redrive policy
4. **Main Queue** — Needs DLQ ARN
5. **Lambda functions** — Need queue ARNs and role ARN
6. **Event source mappings** — Connect queues to Lambda functions

Terraform handles this dependency graph automatically via implicit references (`aws_sqs_queue.dlq.arn`).
