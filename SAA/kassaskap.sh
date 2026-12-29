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

# Create key
KEY=alias/bo-nyckel

# describe-key accepts the alias; get-key-policy does not, so use the key ID.
KEYID=$(aws kms describe-key --key-id "$KEY" --profile "$PROFILE" \
  --query KeyMetadata.KeyId --output text) || {
  echo "Could not find key $KEY"
  exit 1
}

aws kms get-key-policy --key-id "$KEYID" --policy-name default \
  --profile "$PROFILE" --output text

#encryp a file
echo 'ScandiShop rabattkod 2027' > hemlig.txt
aws kms encrypt --key-id $KEY --profile "$PROFILE" --plaintext fileb://hemlig.txt \
    --encryption-context projekt=scandishop \
    --query CiphertextBlob --output text | base64 --decode > hemlig.enc \

aws kms decrypt --ciphertext-blob fileb://hemlig.enc --profile "$PROFILE" \
    --encryption-context projekt=scandishop \
    --query Plaintext --output text | base64 --decode

# decrept with wrong encryption-context
aws kms decrypt --ciphertext-blob fileb://hemlig.enc --profile "$PROFILE" \
    --encryption-context projekt=fel --query Plaintext --output text

# generate data key
aws kms generate-data-key --key-id $KEY --key-spec AES_256 --profile "$PROFILE" \
    --query 'keys(@)' --output text

# Upload the file into kassaskåpet (S3 bucket)
BUCKET=bo-kassaskap-1234
aws s3 mb s3://$BUCKET --region eu-north-1 --profile "$PROFILE"
aws s3 cp hemlig.txt s3://$BUCKET/hemlig.txt --profile "$PROFILE" \
    --sse aws:kms --sse-kms-key-id $KEY
aws s3api head-object --bucket $BUCKET --key hemlig.txt --profile "$PROFILE" \
    --query '[ServerSideEncryption,SSEKMSKeyId]' --output text
aws s3 cp s3://$BUCKET/hemlig.txt - --profile "$PROFILE"

# Enable the key
aws kms disable-key --key-id $KEYID --profile "$PROFILE"
aws s3 cp s3://$BUCKET/hemlig.txt - --profile "$PROFILE"

aws kms enable-key --key-id $KEYID --profile "$PROFILE"
aws s3 cp s3://$BUCKET/hemlig.txt - --profile "$PROFILE"

# Check KMS status
aws kms describe-key --key-id alias/bo-nyckel --profile AWSAdministratorAccess-250961367330 --query KeyMetadata.KeyState --output text

# Clear all instances
# Buckets whose name starts with "bo"
aws s3api list-buckets --profile "$PROFILE" \
  --query "Buckets[?starts_with(Name,'bo')].[Name,CreationDate]" --output table

aws s3 rb s3://$BUCKET --force --profile $PROFILE

# KMS aliases whose name starts with "alias/bo"
aws kms list-aliases --profile "$PROFILE" \
    --query "Aliases[?starts_with(AliasName,'alias/bo')].[AliasName,TargetKeyId]" --output table

aws kms delete-alias --alias-name alias/bo-nyckel --profile $PROFILE

