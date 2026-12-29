#!/bin/bash

# Schedules deletion of one customer managed KMS key (7 days).
# If alias is delted, then the keyID can not be retrived using describe-key, go to the consol
# Usage: ./delete_key.sh <key-id>
# Cancel within the window with:
#   aws kms cancel-key-deletion --key-id <key-id> --profile $PROFILE

PROFILE="AWSAdministratorAccess-250961367330"
KEYID="${1:-}"

if [ -z "$KEYID" ]; then
  echo "Usage: ./delete_key.sh <key-id>"
  exit 1
fi

# If the SSO session is missing or expired, start the login.
if ! aws sts get-caller-identity --profile "$PROFILE" >/dev/null 2>&1; then
  echo "SSO session missing or expired. Starting login..."
  aws sso login --profile "$PROFILE" --use-device-code --no-browser || {
    echo "Login failed"
    exit 1
  }
fi

# Read the key's manager and state before changing anything.
KEYMANAGER=$(aws kms describe-key --key-id "$KEYID" --profile "$PROFILE" \
  --query KeyMetadata.KeyManager --output text) || {
  echo "Key $KEYID not found"
  exit 1
}
KEYSTATE=$(aws kms describe-key --key-id "$KEYID" --profile "$PROFILE" \
  --query KeyMetadata.KeyState --output text)

if [ "$KEYMANAGER" != "CUSTOMER" ]; then
  echo "Key $KEYID is not customer managed ($KEYMANAGER). Aborting."
  exit 1
fi

if [ "$KEYSTATE" = "PendingDeletion" ]; then
  echo "Key $KEYID is already pending deletion. Nothing to do."
  exit 0
fi

read -r -p "Schedule deletion of key $KEYID in 7 days? [y/N] " ANSWER
if [ "$ANSWER" != "y" ]; then
  echo "Cancelled. Nothing changed."
  exit 0
fi

aws kms schedule-key-deletion --key-id "$KEYID" --pending-window-in-days 7 \
  --profile "$PROFILE" || {
  echo "Scheduling failed"
  exit 1
}

aws kms describe-key --key-id "$KEYID" --profile "$PROFILE" \
  --query 'KeyMetadata.[KeyState,DeletionDate]' --output text
