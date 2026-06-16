"""
Lambda — notifier
=================
Triggered by SQS (results queue).
Reads config from SSM Parameter Store and sends an HTTP notification.
"""

import json
import logging
import os
import time
import urllib.request
import urllib.error

import boto3

logger = logging.getLogger()
logger.setLevel(logging.INFO)

ssm_client = boto3.client("ssm")

SSM_ENDPOINT_PARAM = os.environ["SSM_ENDPOINT_PARAM"]
SSM_RETRIES_PARAM  = os.environ["SSM_RETRIES_PARAM"]


def get_ssm_parameter(name: str, with_decryption: bool = True) -> str:
    """
    Lê um parâmetro do SSM Parameter Store.
    Vai falhar com AccessDeniedException por causa do BUG 5.
    """
    logger.info(f"Reading SSM parameter: {name}")
    response = ssm_client.get_parameter(Name=name, WithDecryption=with_decryption)
    return response["Parameter"]["Value"]


def send_notification(endpoint: str, payload: dict, max_retries: int) -> bool:
    """Envia notificação HTTP com retry."""
    body = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(
        endpoint,
        data=body,
        headers={"Content-Type": "application/json"},
        method="POST",
    )

    for attempt in range(1, max_retries + 1):
        try:
            logger.info(f"Sending notification (attempt {attempt}/{max_retries})")

            # Simula latência de rede (~5s por tentativa)
            # Junto com o BUG 4 (timeout=3s), isso causa Task timed out
            time.sleep(5)

            with urllib.request.urlopen(req, timeout=10) as response:
                status = response.status
                logger.info(f"Notification sent successfully: HTTP {status}")
                return True

        except urllib.error.HTTPError as e:
            logger.warning(f"HTTP error on attempt {attempt}: {e.code} {e.reason}")
        except Exception as e:
            logger.warning(f"Error on attempt {attempt}: {str(e)}")

        if attempt < max_retries:
            time.sleep(2 ** attempt)  # exponential backoff

    logger.error("All notification attempts failed")
    return False


def lambda_handler(event, context):
    logger.info(f"Event received: {json.dumps(event)}")

    # Lê configurações do SSM — vai falhar com AccessDeniedException (BUG 5)
    endpoint   = get_ssm_parameter(SSM_ENDPOINT_PARAM)
    max_retries = int(get_ssm_parameter(SSM_RETRIES_PARAM, with_decryption=False))

    logger.info(f"Notification endpoint: {endpoint}")
    logger.info(f"Max retries: {max_retries}")

    records = event.get("Records", [])
    success = 0
    failed  = 0

    for record in records:
        try:
            body = json.loads(record["body"])
            logger.info(f"Processing message for order: {body.get('order_id')}")

            ok = send_notification(endpoint, body, max_retries)

            if ok:
                success += 1
            else:
                failed += 1
                raise RuntimeError(f"Failed to notify for order {body.get('order_id')}")

        except Exception as e:
            logger.error(f"Error processing record: {str(e)}", exc_info=True)
            failed += 1
            raise  # Re-raise para que o SQS não delete a mensagem

    logger.info(f"Summary — success: {success}, failed: {failed}")
    return {"success": success, "failed": failed}
