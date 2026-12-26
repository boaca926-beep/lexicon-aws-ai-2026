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

aws sts get-caller-identity --profile "$PROFILE"
# IAM Identity Center creates these roles in each account it assigns. The /aws-reserved/sso.amazonaws.com/ path marks them as Identity Center roles, and you can't edit or delete them from the account.
aws iam list-roles --profile "$PROFILE" \
    --path-prefix /aws-reserved/sso.amazonaws.com/ \
    --query 'Roles[].RoleName' --output text
ROLE=$(aws sts get-caller-identity --profile "$PROFILE" --query Arn --output text | cut -d/ -f2)
aws iam get-role --role-name $ROLE --profile "$PROFILE" --query Role.AssumeRolePolicyDocument

#aws ec2 create-volume --profile "$PROFILE" \
#    --dry-run --availability-zone eu-north-1a --size 50 \

#aws ec2 create-volume --profile "$PROFILE" \
#    --dry-run --availability-zone eu-north-1a --size 200 \

#aws iam create-access-key --user-name ingen-finns --profile "$PROFILE"

#aws iam create-login-profile --user-name ingen-finns --password Test-1234-xyz --profile "$PROFILE"

#aws iam list-roles --path-prefix /aws-reserved/sso.amazonaws.com/ --max-items 1 --profile "$PROFILE"

## Create a SCP roof
