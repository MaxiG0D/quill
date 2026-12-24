#!/usr/bin/env bash
# Deploys Quill's push relay to Google Cloud Run and connects Gmail to it through Pub/Sub.
# Safe to run again: every step updates what is already there.
#
#   Relay/deploy.sh .secrets/AuthKey_ABC123DEFG.p8
#   KEY_ID=ABC123DEFG Relay/deploy.sh        # no key file: keeps the key already stored
#
# Needs gcloud, signed in to an account that owns the project, and billing on the project.
set -euo pipefail

PROJECT="${PROJECT:-quill-514914}"
REGION="${REGION:-northamerica-northeast1}"
TEAM_ID="${TEAM_ID:-NZN9M2VV5J}"
BUNDLE_ID="com.maxig0d.quill"
SERVICE="quill-relay"
TOPIC="gmail"
SUBSCRIPTION="gmail-relay"
SECRET="apns-key"
AUDIENCE="quill-relay"
QUEUE="activities"

KEY_FILE="${1:-}"
if [ -n "$KEY_FILE" ]; then
  KEY_ID="${KEY_ID:-$(basename "$KEY_FILE" .p8 | sed 's/^AuthKey_//')}"
fi
[ -n "${KEY_ID:-}" ] || { echo "Pass the path to the push key (AuthKey_<key ID>.p8), or set KEY_ID to keep the stored one." >&2; exit 1; }
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CLIENT_ID="$(sed -n 's/.*googleClientID = "\(.*\)".*/\1/p' "$ROOT/App/Configuration.swift")"
[ -n "$CLIENT_ID" ] || { echo "No Google client ID in App/Configuration.swift" >&2; exit 1; }

RELAY_ACCOUNT="$SERVICE@$PROJECT.iam.gserviceaccount.com"
PUBSUB_ACCOUNT="quill-pubsub@$PROJECT.iam.gserviceaccount.com"
g() { gcloud --project "$PROJECT" --quiet "$@"; }

g services enable run.googleapis.com cloudbuild.googleapis.com artifactregistry.googleapis.com \
  pubsub.googleapis.com firestore.googleapis.com secretmanager.googleapis.com gmail.googleapis.com \
  cloudtasks.googleapis.com

# Source deploys build as the project's default compute account, which new projects leave without build rights.
NUMBER="$(g projects describe "$PROJECT" --format='value(projectNumber)')"
for role in roles/cloudbuild.builds.builder roles/serviceusage.serviceUsageConsumer roles/logging.logWriter; do
  g projects add-iam-policy-binding "$PROJECT" --member="serviceAccount:$NUMBER-compute@developer.gserviceaccount.com" \
    --role="$role" --condition=None > /dev/null
done

# Where the relay keeps each account's devices and place in the mailbox's history.
g firestore databases describe --database="(default)" > /dev/null 2>&1 \
  || g firestore databases create --database="(default)" --location=nam5

if [ -n "$KEY_FILE" ]; then
  g secrets describe "$SECRET" > /dev/null 2>&1 || g secrets create "$SECRET" --replication-policy=automatic
  g secrets versions add "$SECRET" --data-file="$KEY_FILE" > /dev/null
else
  [ -n "$(g secrets versions list "$SECRET" --filter="state=ENABLED" --limit=1 --format='value(name)' 2>/dev/null)" ] \
    || { echo "No enabled version of '$SECRET' is stored. Pass the .p8 file." >&2; exit 1; }
fi

for account in "$SERVICE" quill-pubsub; do
  g iam service-accounts describe "$account@$PROJECT.iam.gserviceaccount.com" > /dev/null 2>&1 \
    || g iam service-accounts create "$account"
done
g projects add-iam-policy-binding "$PROJECT" --member="serviceAccount:$RELAY_ACCOUNT" \
  --role=roles/datastore.user --condition=None > /dev/null
g secrets add-iam-policy-binding "$SECRET" --member="serviceAccount:$RELAY_ACCOUNT" \
  --role=roles/secretmanager.secretAccessor > /dev/null

# Gmail publishes mailbox changes to the topic as this Google-owned account.
g pubsub topics describe "$TOPIC" > /dev/null 2>&1 || g pubsub topics create "$TOPIC"
g pubsub topics add-iam-policy-binding "$TOPIC" \
  --member="serviceAccount:gmail-api-push@system.gserviceaccount.com" --role=roles/pubsub.publisher > /dev/null

# The queue that ends each Live Activity a minute after its code arrives. The relay signs
# those calls as quill-pubsub, so it checks them the way it checks Pub/Sub.
g tasks queues describe "$QUEUE" --location "$REGION" > /dev/null 2>&1 || g tasks queues create "$QUEUE" --location "$REGION"
g projects add-iam-policy-binding "$PROJECT" --member="serviceAccount:$RELAY_ACCOUNT" \
  --role=roles/cloudtasks.enqueuer --condition=None > /dev/null
g iam service-accounts add-iam-policy-binding "$PUBSUB_ACCOUNT" --member="serviceAccount:$RELAY_ACCOUNT" \
  --role=roles/iam.serviceAccountUser > /dev/null
URL="$(g run services describe "$SERVICE" --region "$REGION" --format='value(status.url)' 2>/dev/null || true)"

# One instance at a time keeps each account's deliveries in order.
g run deploy "$SERVICE" --source "$ROOT/Relay" --region "$REGION" --allow-unauthenticated \
  --service-account "$RELAY_ACCOUNT" --max-instances=1 --memory=256Mi \
  --set-secrets "APNS_KEY=$SECRET:latest" \
  --set-env-vars "GOOGLE_CLIENT_ID=$CLIENT_ID,GMAIL_TOPIC=projects/$PROJECT/topics/$TOPIC,PUBSUB_SERVICE_ACCOUNT=$PUBSUB_ACCOUNT,PUBSUB_AUDIENCE=$AUDIENCE,APNS_KEY_ID=$KEY_ID,APNS_TEAM_ID=$TEAM_ID,APNS_TOPIC=$BUNDLE_ID,TASKS_QUEUE=projects/$PROJECT/locations/$REGION/queues/$QUEUE,RELAY_URL=$URL"
if [ -z "$URL" ]; then
  # The first deploy learns its own address only once it is up.
  URL="$(g run services describe "$SERVICE" --region "$REGION" --format='value(status.url)')"
  g run services update "$SERVICE" --region "$REGION" --update-env-vars "RELAY_URL=$URL"
fi

# Pub/Sub signs each delivery as quill-pubsub, which the relay checks.
NUMBER="$(g projects describe "$PROJECT" --format='value(projectNumber)')"
g iam service-accounts add-iam-policy-binding "$PUBSUB_ACCOUNT" \
  --member="serviceAccount:service-$NUMBER@gcp-sa-pubsub.iam.gserviceaccount.com" \
  --role=roles/iam.serviceAccountTokenCreator > /dev/null
PUSH=(--push-endpoint="$URL/gmail" --push-auth-service-account="$PUBSUB_ACCOUNT" --push-auth-token-audience="$AUDIENCE"
  --ack-deadline=60 --message-retention-duration=1h --expiration-period=never)
if g pubsub subscriptions describe "$SUBSCRIPTION" > /dev/null 2>&1; then
  g pubsub subscriptions update "$SUBSCRIPTION" "${PUSH[@]}"
else
  g pubsub subscriptions create "$SUBSCRIPTION" --topic "$TOPIC" "${PUSH[@]}"
fi

echo
echo "Relay is live. Set pushRelayURL in App/Configuration.swift to:"
echo "$URL"
