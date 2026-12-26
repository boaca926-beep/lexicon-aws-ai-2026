ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
aws sts get-caller-identity
CREDS=$(aws sts assume-role --role-session-name test \
--role-arn arn:aws:iam::$ACCOUNT:role/bo-role-lasare \
--query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken,Expiration]' \
--output text)
export AWS_ACCESS_KEY_ID=$(echo $CREDS | cut -d' ' -f1)
export AWS_SECRET_ACCESS_KEY=$(echo $CREDS | cut -d' ' -f2)
export AWS_SESSION_TOKEN=$(echo $CREDS | cut -d' ' -f3)
echo Expiration: $(echo $CREDS | cut -d' ' -f4)
aws sts get-caller-identity
