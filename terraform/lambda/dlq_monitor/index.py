import json
import boto3
import logging
import os
from datetime import datetime, timezone

logger = logging.getLogger()
logger.setLevel(logging.INFO)

sns_client = boto3.client("sns")


def lambda_handler(event, context):
    """
    Triggered when messages arrive in the DLQ.
    Analyzes failure pattern, logs structured data, publishes SNS alert.
    """
    SNS_TOPIC_ARN = os.environ.get("SNS_TOPIC_ARN", "")
    failed_messages = []

    for record in event["Records"]:
        message_id = record["messageId"]
        body = record["body"]
        attrs = record.get("attributes", {})
        receive_count = attrs.get("ApproximateReceiveCount", "unknown")

        sent_ts = int(attrs.get("SentTimestamp", 0))
        first_recv_ts = int(attrs.get("ApproximateFirstReceiveTimestamp", 0))
        time_in_queue_s = (first_recv_ts - sent_ts) / 1000 if sent_ts and first_recv_ts else -1

        failed_messages.append({
            "messageId": message_id,
            "body": body,
            "totalAttempts": receive_count,
            "timeInQueueSeconds": round(time_in_queue_s, 1),
            "arrivedInDLQ": datetime.now(timezone.utc).isoformat(),
        })

        logger.error(
            f"[DLQ_ARRIVAL] message_id={message_id} | "
            f"totalAttempts={receive_count} | "
            f"timeInQueue={time_in_queue_s:.1f}s | body={body}"
        )

    # Publish SNS alert
    if SNS_TOPIC_ARN and failed_messages:
        alert = {
            "alert_type": "DLQ_MESSAGE_ARRIVAL",
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "failed_count": len(failed_messages),
            "messages": failed_messages,
            "action": (
                "Fix the processor bug, then invoke jhon-replay Lambda "
                "to reprocess these messages."
            ),
        }
        try:
            sns_client.publish(
                TopicArn=SNS_TOPIC_ARN,
                Subject=f"[DLQ ALERT] {len(failed_messages)} message(s) failed after 3 attempts",
                Message=json.dumps(alert, indent=2),
            )
            logger.info(f"SNS alert published for {len(failed_messages)} message(s)")
        except Exception as e:
            logger.error(f"Failed to publish SNS alert: {e}")

    return {"statusCode": 200, "analyzed": len(failed_messages)}
