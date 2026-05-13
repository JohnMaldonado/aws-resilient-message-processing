# Troubleshooting

## terraform init hangs with no output

**Symptom:** `terraform init` runs but never progresses past the provider download step.

**Root cause:** Network connectivity issue reaching `registry.terraform.io`.

**Fix:**
```bash
# Verify internet and AWS connectivity first
aws sts get-caller-identity
curl -I https://registry.terraform.io

# If providers were previously downloaded, re-use them
terraform init -upgrade
```

**Prevention:** Run `aws sts get-caller-identity` before any Terraform operation to confirm credentials and connectivity are active.

---

## Messages not appearing in DLQ after failures

**Symptom:** Processor Lambda logs show failures at attempt 3/3 but DLQ depth stays at 0.

**Root cause:** The redrive policy was not applied correctly at queue creation, or the DLQ ARN in the policy is wrong.

**Fix:**
```bash
# Verify the redrive policy is set on the main queue
aws sqs get-queue-attributes \
  --queue-url $(aws sqs get-queue-url --queue-name jhon-main-queue --query 'QueueUrl' --output text) \
  --attribute-names RedrivePolicy \
  --query 'Attributes.RedrivePolicy' \
  --output text

# Should return JSON with deadLetterTargetArn and maxReceiveCount
```

If empty, re-run `terraform apply -auto-approve`.

---

## DLQ monitor Lambda not triggering

**Symptom:** Messages are in the DLQ but `jhon-dlq-monitor` never fires.

**Root cause:** Event source mapping between DLQ and monitor Lambda is disabled or missing.

**Fix:**
```bash
aws lambda list-event-source-mappings \
  --function-name jhon-dlq-monitor \
  --query 'EventSourceMappings[*].{State:State,UUID:UUID}' \
  --output table

# If State is "Disabled", enable it
aws lambda update-event-source-mapping \
  --uuid <UUID-from-above> \
  --enabled
```

---

## SNS alert not received via email

**Symptom:** DLQ monitor logs show "SNS alert published" but no email arrives.

**Root cause:** Email subscription was not confirmed.

**Fix:** Check your inbox for the AWS SNS confirmation email and click the confirmation link. Until confirmed, SNS will not deliver messages to that endpoint.

---

## replay Lambda returns `replayed: 0`

**Symptom:** Invoke `jhon-replay` but it returns `{"replayed": 0}`.

**Root cause:** The DLQ is empty. The `jhon-dlq-monitor` Lambda consumed the messages when it triggered (SQS event source mappings consume and delete messages from the queue).

**Context:** This is expected behavior. The DLQ monitor and the replay Lambda both read from the same DLQ. In production, you would either:
- Disable the monitor event source mapping before running replay
- Use SQS message visibility temporarily to "hide" messages from the monitor

**Workaround to test replay end-to-end:**
```bash
# 1. Disable the DLQ monitor trigger temporarily
MAPPING_UUID=$(aws lambda list-event-source-mappings \
  --function-name jhon-dlq-monitor \
  --query 'EventSourceMappings[0].UUID' --output text)

aws lambda update-event-source-mapping --uuid $MAPPING_UUID --no-enabled

# 2. Send messages and wait for them to reach DLQ
python3 scripts/send_messages.py
sleep 180  # wait for retries to exhaust

# 3. Run replay
aws lambda invoke --function-name jhon-replay \
  --payload '{"dry_run": false}' \
  --cli-binary-format raw-in-base64-out /tmp/out.json && cat /tmp/out.json

# 4. Re-enable the monitor
aws lambda update-event-source-mapping --uuid $MAPPING_UUID --enabled
```

---

## Python 3.9 deprecation warning

**Symptom:**
```
PythonDeprecationWarning: Boto3 will no longer support Python 3.9 starting April 29, 2026
```

**Root cause:** Local macOS Python is 3.9. The scripts run locally with the system Python.

**Fix:** The Lambda functions use Python 3.12 (set in Terraform) — no issue there. For the local scripts, upgrade your Python or use a virtualenv:
```bash
brew install python@3.12
python3.12 scripts/send_messages.py
```
