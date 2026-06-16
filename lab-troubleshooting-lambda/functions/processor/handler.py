"""
Lambda — processor
==================
Triggered by S3 ObjectCreated events.
Reads a JSON file from S3, validates it, and sends the result to SQS.
"""

import json
import logging
import os
import time
import urllib.request

import boto3

logger = logging.getLogger()
logger.setLevel(logging.INFO)

s3_client = boto3.client("s3")
sqs_client = boto3.client("sqs")

RESULTS_QUEUE_URL = os.environ["RESULTS_QUEUE_URL"]


def lambda_handler(event, context):
    logger.info(f"Event received: {json.dumps(event)}")

    records = event.get("Records", [])
    processed = 0
    errors = 0

    for record in records:
        bucket = record["s3"]["bucket"]["name"]
        key = record["s3"]["object"]["key"]

        logger.info(f"Processing s3://{bucket}/{key}")

        try:
            # Simula processamento que pode levar até 15s em arquivos grandes
            # (expõe BUG 6: timeout de 3s)
            time.sleep(2)

            # Lê o arquivo do S3 — vai falhar com AccessDenied por causa do BUG 1
            response = s3_client.get_object(Bucket=bucket, Key=key)
            content = json.loads(response["Body"].read().decode("utf-8"))

            logger.info(f"File content: {json.dumps(content)}")

            # Valida campos obrigatórios
            required_fields = ["order_id", "customer_name", "amount"]
            missing = [f for f in required_fields if f not in content]
            if missing:
                raise ValueError(f"Missing required fields: {missing}")

            # Envia resultado para SQS — vai falhar com AccessDenied por causa do BUG 2
            result = {
                "order_id": content["order_id"],
                "customer_name": content["customer_name"],
                "amount": content["amount"],
                "status": "processed",
                "source_key": key,
            }

            sqs_client.send_message(
                QueueUrl=RESULTS_QUEUE_URL,
                MessageBody=json.dumps(result),
                MessageAttributes={
                    "source": {
                        "StringValue": "processor",
                        "DataType": "String",
                    }
                },
            )

            logger.info(f"Result sent to SQS for order {content['order_id']}")
            processed += 1

        except Exception as e:
            logger.error(f"Error processing {key}: {str(e)}", exc_info=True)
            errors += 1

    summary = {"processed": processed, "errors": errors, "total": len(records)}
    logger.info(f"Processing summary: {json.dumps(summary)}")

    return summary
