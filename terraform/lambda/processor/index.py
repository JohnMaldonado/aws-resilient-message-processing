import json
import random
import logging

logger = logging.getLogger()
logger.setLevel(logging.INFO)


def lambda_handler(event, context):
    """
    Processes SQS messages with 20% simulated failure rate.

    SUCCESS → returns normally → SQS deletes the message
    FAILURE → raises Exception → SQS keeps message, increments ReceiveCount
              After ReceiveCount == maxReceiveCount (3), redrive policy
              moves the message to the DLQ automatically.
    """
    for record in event["Records"]:
        message_id = record["messageId"]
        body = record["body"]
        receive_count = int(
            record["attributes"].get("ApproximateReceiveCount", 1)
        )

        logger.info(
            f"[ATTEMPT {receive_count}/3] Processing message {message_id} | body={body}"
        )

        if random.random() < 0.20:
            logger.error(
                f"[FAIL] message_id={message_id} | attempt={receive_count}/3 | body={body}"
            )
            raise Exception(
                f"Simulated failure for message {message_id} (attempt {receive_count}/3)"
            )

        logger.info(
            f"[SUCCESS] message_id={message_id} | attempt={receive_count}/3 | body={body}"
        )

    return {"statusCode": 200, "processed": len(event["Records"])}
