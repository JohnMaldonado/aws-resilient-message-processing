#!/usr/bin/env python3
"""
Send 100 test messages to jhon-main-queue.
Run AFTER terraform apply.

Usage:
    python3 scripts/send_messages.py
"""

import boto3
import json
import time
from datetime import datetime, timezone

sqs = boto3.client("sqs", region_name="us-east-1")

queue_url = sqs.get_queue_url(QueueName="jhon-main-queue")["QueueUrl"]
print(f"Sending 100 messages to: {queue_url}\n")

sent = 0
batch = []

for i in range(1, 101):
    body = json.dumps({
        "messageNumber": i,
        "sensor": f"SENSOR-{(i % 10) + 1:03d}",
        "reading": round(50 + (i * 0.7) % 30, 2),
        "unit": "PSI",
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "source": "assignment-17",
    })
    batch.append({"Id": str(i), "MessageBody": body})

    if len(batch) == 10:
        resp = sqs.send_message_batch(QueueUrl=queue_url, Entries=batch)
        ok = len(resp.get("Successful", []))
        sent += ok
        print(f"  Batch {i // 10:02d}: {ok}/10 sent")
        batch = []
        time.sleep(0.1)

print(f"\n✅ Total sent: {sent}/100")
print("Wait 2-3 minutes, then run validate.sh to check DLQ depth.")
