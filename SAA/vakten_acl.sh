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

# Make sure API is created from vakten_api.sh, and API ID is correct
#https://22297qb4ea.execute-api.eu-north-1.amazonaws.com/prod
API=22297qb4ea

# Create web ACL:en

: '
The file defines three rules for the Web ACL. WAF evaluates them in order of Priority, starting with the lowest number. Each rule has a name, an action or override, a statement that matches requests, and visibility settings.

1. blockera-skanner (Priority 0)

Statement: A regex match on the user-agent header. The LOWERCASE transform lets skanner match regardless of capitalization.
Action: Block. A request whose User-Agent contains "skanner" is rejected with 403.
Purpose: Blocks requests from scanning tools that identify themselves in the User-Agent header.
2. aws-sqli (Priority 1)

Statement: The AWS managed rule group AWSManagedRulesSQLiRuleSet. AWS maintains its rules and updates them for you.
Action: OverrideAction: None. The rule group uses its own actions, which normally block matching requests. This differs from Action, which is used for custom rules.
Purpose: Blocks common SQL injection patterns.
3. begransa-takt (Priority 2)

Statement: A rate-based rule. It counts requests per IP address in a 60-second window.
Action: Block. An IP that sends more than 10 requests in that window is blocked for the rest of the window.
Purpose: Limits the request rate from one client.
VisibilityConfig in each rule controls the CloudWatch metrics and the sampled requests that appear in the WAF console. MetricName is the metric name used in CloudWatch.

Rule 1 matches only the User-Agent header. A plain curl request sends curl/... as its User-Agent, so it does not match rule 1. This affects what you see in your tests. Check which headers your test sends before you predict the result.
'

cat > regler.json <<'EOF'
[
  {
    "Name": "blockera-skanner",
    "Priority": 0,
    "Action": { "Block": {} },
    "Statement": {
      "RegexMatchStatement": {
        "RegexString": "skanner",
        "FieldToMatch": { "SingleHeader": { "Name": "user-agent" } },
        "TextTransformations": [ { "Priority": 0, "Type": "LOWERCASE" } ]
      }
    },
    "VisibilityConfig": {
      "SampledRequestsEnabled": true,
      "CloudWatchMetricsEnabled": true,
      "MetricName": "skanner"
    }
  },
  {
    "Name": "aws-sqli",
    "Priority": 1,
    "OverrideAction": { "None": {} },
    "Statement": {
      "ManagedRuleGroupStatement": {
        "VendorName": "AWS",
        "Name": "AWSManagedRulesSQLiRuleSet"
      }
    },
    "VisibilityConfig": {
      "SampledRequestsEnabled": true,
      "CloudWatchMetricsEnabled": true,
      "MetricName": "sqli"
    }
  },
  {
    "Name": "begransa-takt",
    "Priority": 2,
    "Action": { "Block": {} },
    "Statement": {
      "RateBasedStatement": {
        "Limit": 10,
        "EvaluationWindowSec": 60,
        "AggregateKeyType": "IP"
      }
    },
    "VisibilityConfig": {
      "SampledRequestsEnabled": true,
      "CloudWatchMetricsEnabled": true,
      "MetricName": "takt"
    }
  }
]
EOF

# Couple the security and try it
# Turns on sampled requests and CloudWatch metrics, and appends MetricName=bo-vakten, which names the metric in CloudWatch. 
# VC is the visibility config in CLI shorthand, a comma-separated list of key=value pairs
VC=SampledRequestsEnabled=true,CloudWatchMetricsEnabled=true
VC=$VC,MetricName=bo-vakten

# Create ACL
ACL=$(aws wafv2 create-web-acl --name bo-vakten --scope REGIONAL \
	  --default-action Allow={} --rules file://regler.json \
	  --visibility-config $VC --query Summary.ARN --output text)

# Removes everything up to the last / in the ARN, leaving the Web ACL ID. The ARN has the form arn:aws:wafv2:eu-north-1:<account>:regional/webacl/<name>/<id>
ID=${ACL##*/}

# Attaches the ACL to the stage. The resource ARN arn:aws:apigateway:eu-north-1::/restapis/$API/stages/prod points at that stage.
aws wafv2 associate-web-acl --web-acl-arn $ACL --resource-arn \
    arn:aws:apigateway:eu-north-1::/restapis/$API/stages/prod

# To check if association is already done, run the following in a separate terminal:
#aws wafv2 get-web-acl-for-resource \
#  --resource-arn arn:aws:apigateway:eu-north-1::/restapis/22297qb4ea/stages/prod \
#  --profile AWSAdministratorAccess-250961367330 --region eu-north-1 \
#  --query "WebACL.Name" --output text
#It should return: bo-vakten
