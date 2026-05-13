#!/bin/bash
# Validate Assignment 17 — run after sending 100 messages
# Usage: bash scripts/validate.sh

REGION="us-east-1"
PREFIX="jhon"

echo "======================================================"
echo " Assignment 17 — SQS DLQ Validation"
echo "======================================================"

MAIN_URL=$(aws sqs get-queue-url --queue-name ${PREFIX}-main-queue \
  --region $REGION --query 'QueueUrl' --output text)

DLQ_URL=$(aws sqs get-queue-url --queue-name ${PREFIX}-failed-messages \
  --region $REGION --query 'QueueUrl' --output text)

echo ""
echo "1. MAIN QUEUE depth:"
aws sqs get-queue-attributes --queue-url $MAIN_URL \
  --attribute-names ApproximateNumberOfMessages ApproximateNumberOfMessagesNotVisible \
  --region $REGION --output table

echo ""
echo "2. DLQ depth:"
aws sqs get-queue-attributes --queue-url $DLQ_URL \
  --attribute-names ApproximateNumberOfMessages \
  --region $REGION --output table

echo ""
echo "3. Lambda functions:"
aws lambda list-functions --region $REGION \
  --query "Functions[?starts_with(FunctionName,'${PREFIX}')].{Name:FunctionName,State:State}" \
  --output table

echo ""
echo "4. Recent processor logs (last 5 min):"
aws logs tail /aws/lambda/${PREFIX}-processor \
  --since 5m --format short --region $REGION 2>/dev/null | tail -20

echo ""
echo "5. Recent DLQ monitor logs:"
aws logs tail /aws/lambda/${PREFIX}-dlq-monitor \
  --since 5m --format short --region $REGION 2>/dev/null | tail -10

echo ""
echo "======================================================"
echo " To replay DLQ messages:"
echo "   aws lambda invoke --function-name ${PREFIX}-replay \\"
echo "     --payload '{\"dry_run\": false}' \\"
echo "     --cli-binary-format raw-in-base64-out /tmp/replay-out.json"
echo "   cat /tmp/replay-out.json"
echo "======================================================"
