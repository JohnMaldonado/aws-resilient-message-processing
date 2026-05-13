import json
import boto3
import logging
import os
from datetime import datetime, timezone

logger = logging.getLogger()
logger.setLevel(logging.INFO)

sqs_client = boto3.client("sqs")


def lambda_handler(event, context):
    """
    Replay mechanism: drains DLQ and re-sends all messages to main queue.

    Invoke manually AFTER fixing the root cause.

    Input event (optional):
    {
        "max_messages": 100,   // default 1000
        "dry_run": false       // if true, logs without sending
    }
    """
    DLQ_URL = os.environ.get("DLQ_URL", "")
    MAIN_QUEUE_URL = os.environ.get("MAIN_QUEUE_URL", "")
    max_messages = event.get("max_messages", 1000)
    dry_run = event.get("dry_run", False)

    logger.info(
        f"Starting replay | dry_run={dry_run} | max={max_messages} | "
        f"dlq={DLQ_URL} | target={MAIN_QUEUE_URL}"
    )

    replayed = 0
    errors = 0

    while replayed < max_messages:
        response = sqs_client.receive_message(
            QueueUrl=DLQ_URL,
            MaxNumberOfMessages=min(10, max_messages - replayed),
            WaitTimeSeconds=1,
            AttributeNames=["All"],
        )
        messages = response.get("Messages", [])
        if not messages:
            logger.info("DLQ is empty — replay complete")
            break

        for msg in messages:
            try:
                if not dry_run:
                    sqs_client.send_message(
                        QueueUrl=MAIN_QUEUE_URL,
                        MessageBody=msg["Body"],
                        MessageAttributes={
                            "ReplayedAt": {
                                "StringValue": datetime.now(timezone.utc).isoformat(),
                                "DataType": "String",
                            }
                        },
                    )
                    sqs_client.delete_message(
                        QueueUrl=DLQ_URL,
                        ReceiptHandle=msg["ReceiptHandle"],
                    )
                replayed += 1
                logger.info(
                    f"[{'DRY_RUN' if dry_run else 'REPLAYED'}] "
                    f"message_id={msg['MessageId']} | body={msg['Body']}"
                )
            except Exception as e:
                errors += 1
                logger.error(f"Failed to replay {msg.get('MessageId')}: {e}")

    logger.info(f"Replay done | replayed={replayed} | errors={errors}")
    return {
        "statusCode": 200,
        "replayed": replayed,
        "errors": errors,
        "dry_run": dry_run,
    }
