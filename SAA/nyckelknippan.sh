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

# Create a random password
DBPW=$(aws secretsmanager get-random-password --password-length 20 \
--exclude-punctuation --query RandomPassword --output text)
echo $DBPW

# Create the first secret with pair of username and password
#aws secretsmanager create-secret --name bo/scandishop/db \
#    --secret-string "{\"username\":\"shopadmin\",\"password\":\"$DBPW\"}"

# Create the second secret
#aws secretsmanager create-secret --name bo/scandishop/betalning \
#    --secret-string sk_test_scandishop_1234

# Describe secrets
aws secretsmanager describe-secret --secret-id bo/scandishop/db

# Create a SecureString
#aws ssm put-parameter --name /bo/scandishop/butik \
#    --type SecureString --value 'ScandiShop Stockholm'

# read the string without --with-decryption
aws ssm get-parameter --name /bo/scandishop/butik \
--query Parameter.Value --output text

# read the string with --with-decryption
aws ssm get-parameter --name /bo/scandishop/butik --with-decryption \
--query Parameter.Value --output text

# bo-pol-app role and bo-pol-hemlighet are created
# Get the secret value with the IAM role
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
CREDS=$(aws sts assume-role --role-session-name test \
	    --role-arn arn:aws:iam::$ACCOUNT:role/bo-role-app \
	    --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' \
	    --output text)
export AWS_ACCESS_KEY_ID=$(echo $CREDS | cut -d' ' -f1)
export AWS_SECRET_ACCESS_KEY=$(echo $CREDS | cut -d' ' -f2)
export AWS_SESSION_TOKEN=$(echo $CREDS | cut -d' ' -f3)
#aws secretsmanager get-secret-value --secret-id bo/scandishop/db \
#    --query SecretString --output text

#aws secretsmanager get-secret-value --secret-id bo/scandishop/betalning \
#    --query SecretString --output text

#aws ssm get-parameter --name /bo/scandishop/butik --with-decryption

echo AWS_ACCESS_KEY_ID=$AWS_ACCESS_KEY_ID
echo AWS_SECRET_ACCESS_KEY=$AWS_SECRET_ACCESS_KEY
echo AWS_SESSION_TOKEN=$AWS_SESSION_TOKEN

unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
echo AWS_ACCESS_KEY_ID=$AWS_ACCESS_KEY_ID
echo AWS_SECRET_ACCESS_KEY=$AWS_SECRET_ACCESS_KEY
echo AWS_SESSION_TOKEN=$AWS_SESSION_TOKEN

# Read certificate and import my own
# Get one from aws.amazon.com
openssl s_client -connect aws.amazon.com:443 -servername aws.amazon.com \
	-showcerts </dev/null 2>/dev/null | grep -E ' s:| i:'
# Create my own certificate
# Använd -nodes, annars kräver nyckeln ett lösenord och importen misslyckas
openssl req -x509 -newkey rsa:2048 -nodes -keyout key.pem -out cert.pem \
	-days 30 -subj "/CN=bo.scandishop.example.com" \
	-addext "subjectAltName=DNS:bo.scandishop.example.com"

# Read off certificates
# Kedjan har tre nivåer. Varje rad har s: (subject, vem certifikatet gäller för) och i: (issuer, vem som signerat det).
#0, löv-certifikatet: aws.amazon.com är utfärdat av Amazon RSA 2048 M04. Det är certifikatet som webbservern visar.
#1, mellanliggande CA: Amazon RSA 2048 M04 är utfärdat av Amazon Root CA 1.
#2, rotcertifikatet: Amazon Root CA 1 är signerat av Starfield Services Root Certificate Authority - G2. Det är en korsignering, så Amazons rot är betrodd i flera webbläsare och operativsystem.
# Jämfört med ditt eget certifikat finns det två skillnader:
#Ditt certifikat har bara ett nivå. Subject och issuer är samma, och ingen CA har signerat det.
#aws.amazon.com-kedjan har en CA mellan certifikatet och roten. Den CA:n är det som gör att webbläsaren litar på certifikatet.
#Du ska alltså se att ditt certifikat inte kan verifieras av en klient som bara litar på kända CA:er. Det är därför du inte ska använda det publikt.

openssl x509 -in cert.pem -noout -subject -issuer -dates

# Import certificate
CERT=$(aws acm import-certificate --certificate fileb://cert.pem \
	   --private-key fileb://key.pem --query CertificateArn --output text)

# Read status
aws acm describe-certificate --certificate-arn $CERT \
    --query 'Certificate.[Type,Status,RenewalEligibility]' --output text

# Requre a public certificat
REQ=$(aws acm request-certificate \
	  --domain-name bo-scandishop.example.se --validation-method DNS \
	  --query CertificateArn --output text)
echo REQ=$REQ

# Check cert status
# ACM kräver att du lägger in CNAME-posten i DNS för domänen. Eftersom du inte kontrollerar example.com kan ingen lägga in posten, så valideringen aldrig lyckas.
#Certifikatet började i PENDING_VALIDATION och blev FAILED när ACM gav upp efter en tidsgräns. Så fungerar DNS-valideringen i övningen, och det är förväntat.

aws acm describe-certificate --certificate-arn $REQ \
    --query 'Certificate.[Status,DomainValidationOptions[0].ResourceRecord,FailureReason]'

aws acm describe-certificate --certificate-arn $REQ --query 'Certificate.DomainValidationOptions[0].ResourceRecord'

# List existing cert.
aws acm list-certificates --region eu-north-1 --query 'CertificateSummaryList[].[DomainName,Status,Type,CertificateArn]' --output table

