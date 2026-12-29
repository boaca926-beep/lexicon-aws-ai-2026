#!/bin/bash

PROFILE="AWSAdministratorAccess-250961367330"
ROLE_NM="bo-role-lasare"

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

# List all S3 buckets with this profile (the admin SSO session, not bo-role-lasare).
echo "S3 buckets:"
aws s3api list-buckets --profile "$PROFILE" --query "Buckets[?contains(Name, \`bo-\`)].Name" --output text || {
  echo "Listing buckets failed"
  exit 1
}

# To list roles with a name filter
echo "Roles:"
aws iam list-roles --profile "$PROFILE" --query "Roles[?contains(RoleName, \`bo-\`)].RoleName" --output text || {
  echo "Listing roles failed"
  exit 1
}

# List policies couple to a given role
echo "Polices coupled to ${ROLE_NM}"
aws iam list-attached-role-policies --role-name "$ROLE_NM" --profile "$PROFILE" || {
  echo "Listing polices failed"
  exit 1
}
