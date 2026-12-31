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

# Build a TEST API i API Gateway med en mock-integration
API=$(aws apigateway create-rest-api --name bo-vakten-api \
	  --endpoint-configuration types=REGIONAL --query id --output text)

# Get the API ID
ROOT=$(aws apigateway get-resources --rest-api-id $API \
	   --query 'items[0].id' --output text)
echo $ROOT

# Add put-method
aws apigateway put-method --rest-api-id $API --resource-id $ROOT \
    --http-method GET --authorization-type NONE

# The command connects the GET method on the root resource to a MOCK integration. API Gateway answers this request itself, without calling Lambda or another service.
aws apigateway put-integration --rest-api-id $API --resource-id $ROOT \
    --http-method GET --type MOCK \
    --request-templates '{"application/json":"{\"statusCode\": 200}"}'

# This command declares that the GET method on the root resource can return HTTP status 200. It defines the response shape, but it does not send a response.
aws apigateway put-method-response --rest-api-id $API \
    --resource-id $ROOT --http-method GET --status-code 200

# This command defines the body that API Gateway returns for status 200 on the GET method.
aws apigateway put-integration-response --rest-api-id $API \
    --resource-id $ROOT --http-method GET --status-code 200 \
    --response-templates '{"application/json":"{\"butik\": \"ScandiShop\"}"}'

# Publishes the current API configuration to a stage named prod.
aws apigateway create-deployment --rest-api-id $API --stage-name prod

# API is ready
URL=https://$API.execute-api.eu-north-1.amazonaws.com/prod
echo $URL
curl -s $URL; echo
curl -i $URL; echo

