# SQS Dead Letter Queue Processing

Resilient message processing pipeline on AWS using SQS, Lambda, SNS, and Terraform. Implements retry logic, dead letter queue monitoring, and a replay mechanism for failed messages.

## Architecture

```
Producer (send_messages.py)
        │
        ▼
jhon-main-queue (SQS Standard)
  VisibilityTimeout : 30s
  MaxReceiveCount   : 3
        │
        │  Lambda trigger (batch_size=1)
        ▼
jhon-processor (Lambda)
  80% success / 20% simulated failure
        │
        │  After 3 failed attempts — redrive policy
        ▼
jhon-failed-messages (DLQ)
        │
        │  Lambda trigger
        ▼
jhon-dlq-monitor (Lambda)
  Analyzes failure pattern → CloudWatch logs
        │
        ▼
jhon-dlq-alerts (SNS Topic)
  Email / webhook alert

━━━ Manual replay ━━━━━━━━━━━━━━━━━━━
jhon-replay (Lambda)
  Drains DLQ → re-sends to main queue

━━━ FIFO variant ━━━━━━━━━━━━━━━━━━━━
jhon-main-queue.fifo
  Ordered delivery + content-based deduplication
```

## Stack

| Service | Purpose |
|---|---|
| SQS Standard | Main message queue with redrive policy |
| SQS Standard (DLQ) | Quarantine for messages that exhaust retries |
| SQS FIFO | Ordered queue with deduplication |
| Lambda (Python 3.12) | Message processor, DLQ monitor, replay |
| SNS | Real-time alert on DLQ arrivals |
| CloudWatch Logs | Structured failure analysis |
| IAM | Least-privilege role for all Lambda functions |
| Terraform | Full infrastructure as code |

## Prerequisites

- AWS CLI configured (`aws sts get-caller-identity`)
- Terraform >= 1.3
- Python 3.10+

## Deploy

```bash
cd terraform
terraform init
terraform apply -auto-approve
```

## Send test messages

```bash
python3 scripts/send_messages.py
```

Sends 100 messages. With 20% failure rate and 3 retries, expect a small number to reach the DLQ after exhausting all attempts.

## Validate

```bash
bash scripts/validate.sh
```

Checks queue depths, Lambda state, and tails recent CloudWatch logs.

## Replay DLQ messages

Run this **after fixing the root cause** of failures:

```bash
# Dry run — see what would be replayed without sending
aws lambda invoke --function-name jhon-replay \
  --payload '{"dry_run": true}' \
  --cli-binary-format raw-in-base64-out /tmp/out.json && cat /tmp/out.json

# Real replay
aws lambda invoke --function-name jhon-replay \
  --payload '{"dry_run": false}' \
  --cli-binary-format raw-in-base64-out /tmp/out.json && cat /tmp/out.json
```

## Folder structure

```
.
├── terraform/
│   ├── main.tf
│   ├── variables.tf
│   ├── terraform.tfvars
│   ├── iam.tf
│   ├── sns.tf
│   ├── queues.tf
│   ├── lambdas.tf
│   ├── outputs.tf
│   └── lambda/
│       ├── processor/index.py
│       ├── dlq_monitor/index.py
│       └── replay/index.py
├── scripts/
│   ├── send_messages.py
│   └── validate.sh
├── docs/
│   ├── architecture.md
│   └── troubleshooting.md
└── README.md
```

## Cleanup

```bash
cd terraform
terraform destroy -auto-approve
```

## Documentation

- [Architecture](docs/architecture.md)
- [Troubleshooting](docs/troubleshooting.md)
