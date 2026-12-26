#!/bin/bash

PROFILE="AWSAdministratorAccess-250961367330"

# If the SSO session is missing or expired, start the login.
# --use-device-code prints a link and code; approve them in your browser,
# then the script continues.
if ! aws sts get-caller-identity --profile "$PROFILE" >/dev/null 2>&1; then
  echo "SSO session missing or expired. Starting login..."
  aws sso login --profile "$PROFILE" --use-device-code --no-browser || {
    echo "Login failed"
    exit 1
  }
fi

ACCOUNT=$(aws sts get-caller-identity --profile "$PROFILE" --query Account --output text) || {
  echo "No valid credentials after login"
  exit 1
}

echo "Logged in to account: $ACCOUNT"

# Deploy policies
POL_PATH="/home/mlops/Desktop/lexicon-aws-ai-2026/SAA"
POL1="bo-pol-lasare-bash.json"

aws iam create-policy \
    --policy-name bo-new-policy \
    --policy-document "file://$POL_PATH/$POL1" \
    --profile "$PROFILE"
