#!/bin/bash

export PROFILE="AWSAdministratorAccess-250961367330"
export AWS_PROFILE="$PROFILE"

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


# Get URL and ID from consol API Gateway: bo-vakten-api
URL=https://22297qb4ea.execute-api.eu-north-1.amazonaws.com/prod
ID=e746502e-d1eb-452d-a7b4-11413681ec26

curl -s -o /dev/null -w "%{http_code}\n" $URL
#curl -s -o /dev/null -w "%{http_code}\n" -A "Skanner/1.0" $URL
#curl -s -o /dev/null -w "%{http_code}\n" "$URL?id=1%27%20OR%20%271%27%3D%271"
#curl -s "$URL?id=1%27%20OR%20%271%27%3D%271"; echo


# Rate-based-regeln
#for i in $(seq 1 40); do
#    curl -s -o /dev/null -w "%{http_code} " $URL; sleep 2
#done; echo

curl -s https://checkip.amazonaws.com

aws wafv2 get-rate-based-statement-managed-keys --scope REGIONAL \
    --web-acl-name bo-vakten --web-acl-id $ID --rule-name begransa-takt

# GuardDuty
aws guardduty list-detectors
