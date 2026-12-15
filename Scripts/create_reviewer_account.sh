#!/bin/bash
# Creates the App Store review demo account in Firebase (Auth + Firestore + sample content).
# Usage: ./Scripts/create_reviewer_account.sh
#
# After running, open Firebase Console → Authentication → Users → reviewer@helpdecks.com
# → ⋯ menu → "Mark email as verified" (required unless you ship build with Firestore verify bypass).

set -euo pipefail

PLIST="/Users/noumanabidi/Desktop/Community/Community/GoogleService-Info.plist"
API_KEY=$(/usr/libexec/PlistBuddy -c "Print :API_KEY" "$PLIST")
PROJECT_ID=$(/usr/libexec/PlistBuddy -c "Print :PROJECT_ID" "$PLIST")
BASE_URL="https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents"

REVIEWER_EMAIL="reviewer@helpdecks.com"
REVIEWER_PASSWORD="ReviewHelp2026!"
REVIEWER_USERNAME="helpful-reviewer-26"
REVIEWER_NAME="App Reviewer"

HELPER_EMAIL="demohelper@helpdecks.com"
HELPER_PASSWORD="DemoHelp2026!"
HELPER_USERNAME="kind-neighbor-42"
HELPER_NAME="Demo Helper"

sign_up() {
  local email="$1"
  local password="$2"
  curl -s -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=${API_KEY}" \
    -H "Content-Type: application/json" \
    -d "{\"email\":\"${email}\",\"password\":\"${password}\",\"returnSecureToken\":true}"
}

sign_in() {
  local email="$1"
  local password="$2"
  curl -s -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${API_KEY}" \
    -H "Content-Type: application/json" \
    -d "{\"email\":\"${email}\",\"password\":\"${password}\",\"returnSecureToken\":true}"
}

ensure_auth_user() {
  local email="$1"
  local password="$2"
  local label="$3"
  local resp
  resp="$(sign_up "$email" "$password")"
  if echo "$resp" | grep -q '"localId"'; then
    echo "Created Auth user: ${label}" >&2
  elif echo "$resp" | grep -q "EMAIL_EXISTS"; then
    echo "Auth user exists: ${label}; signing in..." >&2
    resp="$(sign_in "$email" "$password")"
    if ! echo "$resp" | grep -q '"localId"'; then
      echo "Sign-in failed for ${label}: ${resp}" >&2
      exit 1
    fi
  else
    echo "Auth error for ${label}: ${resp}" >&2
    exit 1
  fi
  printf '%s' "$resp"
}

parse_json_field() {
  python3 - <<'PY' "$1" "$2"
import json, sys
raw = sys.argv[1]
field = sys.argv[2]
try:
    data = json.loads(raw)
except json.JSONDecodeError:
    print(f"Invalid JSON while reading {field}: {raw[:200]!r}", file=sys.stderr)
    raise SystemExit(1)
if field not in data:
    print(f"Missing field {field!r} in response: {raw[:200]!r}", file=sys.stderr)
    raise SystemExit(1)
print(data[field])
PY
}

NOW=$(python3 - <<'PY'
from datetime import datetime, timezone
print(datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"))
PY
)

echo "=== Creating / updating reviewer account ==="
REVIEWER_RESP="$(ensure_auth_user "$REVIEWER_EMAIL" "$REVIEWER_PASSWORD" "reviewer")"
REVIEWER_UID=$(parse_json_field "$REVIEWER_RESP" "localId")
REVIEWER_TOKEN=$(parse_json_field "$REVIEWER_RESP" "idToken")

echo "=== Creating / updating demo helper account ==="
HELPER_RESP="$(ensure_auth_user "$HELPER_EMAIL" "$HELPER_PASSWORD" "helper")"
HELPER_AUTH_UID=$(parse_json_field "$HELPER_RESP" "localId")
HELPER_TOKEN=$(parse_json_field "$HELPER_RESP" "idToken")

# Use stable helper id in Firestore for seeded posts (Auth uid for chats).
HELPER_UID="$HELPER_AUTH_UID"

firestore_patch() {
  local token="$1"
  local url="$2"
  local body="$3"
  local label="$4"
  local http
  http=$(curl -s -o /tmp/firestore_resp.json -w "%{http_code}" -X PATCH "${url}" \
    -H "Authorization: Bearer ${token}" \
    -H "Content-Type: application/json" \
    -d "${body}")
  if [[ "$http" != "200" ]]; then
    echo "Failed to write ${label} (HTTP ${http}):" >&2
    cat /tmp/firestore_resp.json >&2
    exit 1
  fi
  echo "Wrote ${label}"
}

# POST createDocument — PATCH is evaluated as update and is denied on missing chats.
firestore_create() {
  local token="$1"
  local collection_path="$2"
  local doc_id="$3"
  local fields_json="$4"
  local label="$5"
  local url="${BASE_URL}/${collection_path}?documentId=${doc_id}"
  local http
  http=$(curl -s -o /tmp/firestore_resp.json -w "%{http_code}" -X POST "${url}" \
    -H "Authorization: Bearer ${token}" \
    -H "Content-Type: application/json" \
    -d "{\"fields\": ${fields_json}}")
  if [[ "$http" == "200" || "$http" == "201" ]]; then
    echo "Wrote ${label}"
    return 0
  fi
  if echo "$(cat /tmp/firestore_resp.json)" | grep -q "ALREADY_EXISTS"; then
    firestore_patch "$token" "${BASE_URL}/${collection_path}/${doc_id}" "{\"fields\": ${fields_json}}" "$label"
    return 0
  fi
  echo "Failed to write ${label} (HTTP ${http}):" >&2
  cat /tmp/firestore_resp.json >&2
  exit 1
}

firestore_delete() {
  local token="$1"
  local url="$2"
  local label="$3"
  local http
  http=$(curl -s -o /tmp/firestore_resp.json -w "%{http_code}" -X DELETE "${url}" \
    -H "Authorization: Bearer ${token}")
  if [[ "$http" == "200" || "$http" == "404" ]]; then
    echo "Cleared ${label}" >&2
  else
    echo "Warning: could not clear ${label} (HTTP ${http})" >&2
  fi
}

USER_FIELDS_COMMON=$(cat <<EOF
    "isEmailVerified": {"booleanValue": true},
    "hasCompletedOnboarding": {"booleanValue": true},
    "createdAt": {"timestampValue": "${NOW}"},
    "lastSeen": {"timestampValue": "${NOW}"},
    "blockedUsers": {"arrayValue": {}},
    "followingUserIds": {"arrayValue": {}},
    "joinedCircleIds": {
      "arrayValue": {
        "values": [
          {"stringValue": "circle_tech"},
          {"stringValue": "circle_medical"},
          {"stringValue": "circle_us_california"}
        ]
      }
    },
    "notificationSettings": {
      "mapValue": {
        "fields": {
          "pushEnabled": {"booleanValue": true},
          "soundEnabled": {"booleanValue": true},
          "circleNotificationsEnabled": {"booleanValue": true},
          "privateMessageNotificationsEnabled": {"booleanValue": true}
        }
      }
    },
    "chatSettings": {
      "mapValue": {
        "fields": {
          "readReceiptsEnabled": {"booleanValue": true},
          "typingIndicatorsEnabled": {"booleanValue": true},
          "lastSeenEnabled": {"booleanValue": true}
        }
      }
    }
EOF
)

write_user_doc() {
  local token="$1"
  local uid="$2"
  local email="$3"
  local username="$4"
  local name="$5"
  local body
  body=$(cat <<EOF
{
  "fields": {
    "id": {"stringValue": "${uid}"},
    "email": {"stringValue": "${email}"},
    "username": {"stringValue": "${username}"},
    "name": {"stringValue": "${name}"},
    ${USER_FIELDS_COMMON}
  }
}
EOF
)
  firestore_patch "$token" \
    "https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents/users/${uid}" \
    "$body" \
    "users/${uid}"
}

write_username_doc() {
  local token="$1"
  local username="$2"
  local uid="$3"
  local email="$4"
  local body
  body=$(cat <<EOF
{
  "fields": {
    "uid": {"stringValue": "${uid}"},
    "email": {"stringValue": "${email}"}
  }
}
EOF
)
  firestore_patch "$token" \
    "https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents/usernames/${username}" \
    "$body" \
    "usernames/${username}"
}

write_user_doc "$REVIEWER_TOKEN" "$REVIEWER_UID" "$REVIEWER_EMAIL" "$REVIEWER_USERNAME" "$REVIEWER_NAME"
write_username_doc "$REVIEWER_TOKEN" "$REVIEWER_USERNAME" "$REVIEWER_UID" "$REVIEWER_EMAIL"

write_user_doc "$HELPER_TOKEN" "$HELPER_UID" "$HELPER_EMAIL" "$HELPER_USERNAME" "$HELPER_NAME"
write_username_doc "$HELPER_TOKEN" "$HELPER_USERNAME" "$HELPER_UID" "$HELPER_EMAIL"

echo "=== Seeding demo posts, offers, and chat ==="

REVIEWER_POST_ID="review_demo_post_001"
HELPER_POST_ID="review_demo_post_002"
PENDING_REQUEST_ID="review_demo_request_pending"
APPROVED_REQUEST_ID="review_demo_request_approved"
CHAT_ID=$(python3 - <<PY
ids = sorted(["$REVIEWER_UID", "$HELPER_UID"])
print("_".join(ids))
PY
)

echo "Clearing previous demo content (if any)..." >&2
firestore_delete "$REVIEWER_TOKEN" "${BASE_URL}/posts/${REVIEWER_POST_ID}" "posts/${REVIEWER_POST_ID}"
firestore_delete "$HELPER_TOKEN" "${BASE_URL}/posts/${HELPER_POST_ID}" "posts/${HELPER_POST_ID}"
firestore_delete "$HELPER_TOKEN" "${BASE_URL}/messageRequests/${PENDING_REQUEST_ID}" "messageRequests/${PENDING_REQUEST_ID}"
firestore_delete "$REVIEWER_TOKEN" "${BASE_URL}/messageRequests/review_demo_request_outgoing" "messageRequests/review_demo_request_outgoing"
firestore_delete "$HELPER_TOKEN" "${BASE_URL}/messageRequests/${APPROVED_REQUEST_ID}" "messageRequests/${APPROVED_REQUEST_ID}"
firestore_delete "$REVIEWER_TOKEN" "${BASE_URL}/privateChats/${CHAT_ID}" "privateChats/${CHAT_ID}"
firestore_delete "$HELPER_TOKEN" "${BASE_URL}/privateChats/${CHAT_ID}/messages/review_chat_msg_1" "chat msg 1"
firestore_delete "$REVIEWER_TOKEN" "${BASE_URL}/privateChats/${CHAT_ID}/messages/review_chat_msg_2" "chat msg 2"
firestore_delete "$HELPER_TOKEN" "${BASE_URL}/privateChats/${CHAT_ID}/messages/review_chat_msg_3" "chat msg 3"

seed_doc() {
  local token="$1"
  local collection="$2"
  local doc_id="$3"
  local json_fields="$4"
  firestore_patch "$token" \
    "https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents/${collection}/${doc_id}" \
    "{\"fields\": ${json_fields}}" \
    "${collection}/${doc_id}"
}

REVIEWER_POST_FIELDS=$(cat <<EOF
{
  "id": {"stringValue": "${REVIEWER_POST_ID}"},
  "circleId": {"stringValue": "circle_tech"},
  "circleName": {"stringValue": "Tech"},
  "authorId": {"stringValue": "${REVIEWER_UID}"},
  "authorName": {"stringValue": "${REVIEWER_NAME}"},
  "authorUsername": {"stringValue": "${REVIEWER_USERNAME}"},
  "authorProfilePic": {"nullValue": null},
  "helpKind": {"stringValue": "get"},
  "title": {"stringValue": "Need help setting up home Wi‑Fi"},
  "body": {"stringValue": "Demo post for App Review — tap Help on other posts to test offers and Messages."},
  "imageURL": {"nullValue": null},
  "likes": {"arrayValue": {}},
  "commentCount": {"integerValue": "0"},
  "shareCount": {"integerValue": "0"},
  "timestamp": {"timestampValue": "${NOW}"}
}
EOF
)

HELPER_POST_FIELDS=$(cat <<EOF
{
  "id": {"stringValue": "${HELPER_POST_ID}"},
  "circleId": {"stringValue": "circle_medical"},
  "circleName": {"stringValue": "Medical"},
  "authorId": {"stringValue": "${HELPER_UID}"},
  "authorName": {"stringValue": "${HELPER_NAME}"},
  "authorUsername": {"stringValue": "${HELPER_USERNAME}"},
  "authorProfilePic": {"nullValue": null},
  "helpKind": {"stringValue": "get"},
  "title": {"stringValue": "Looking for clinic recommendations"},
  "body": {"stringValue": "Sample community post — reviewer account has an outgoing help offer on this post."},
  "imageURL": {"nullValue": null},
  "likes": {"arrayValue": {}},
  "commentCount": {"integerValue": "0"},
  "shareCount": {"integerValue": "0"},
  "timestamp": {"timestampValue": "${NOW}"}
}
EOF
)

seed_doc "$REVIEWER_TOKEN" "posts" "$REVIEWER_POST_ID" "$REVIEWER_POST_FIELDS"
seed_doc "$HELPER_TOKEN" "posts" "$HELPER_POST_ID" "$HELPER_POST_FIELDS"

PENDING_REQUEST_FIELDS=$(cat <<EOF
{
  "id": {"stringValue": "${PENDING_REQUEST_ID}"},
  "requesterId": {"stringValue": "${HELPER_UID}"},
  "requesterName": {"stringValue": "${HELPER_NAME}"},
  "requesterProfilePic": {"nullValue": null},
  "recipientId": {"stringValue": "${REVIEWER_UID}"},
  "recipientName": {"stringValue": "${REVIEWER_NAME}"},
  "postId": {"stringValue": "${REVIEWER_POST_ID}"},
  "postTitle": {"stringValue": "Need help setting up home Wi‑Fi"},
  "postCircleName": {"stringValue": "Tech"},
  "status": {"stringValue": "pending"},
  "createdAt": {"timestampValue": "${NOW}"},
  "chatId": {"nullValue": null}
}
EOF
)

OUTGOING_REQUEST_FIELDS=$(cat <<EOF
{
  "id": {"stringValue": "review_demo_request_outgoing"},
  "requesterId": {"stringValue": "${REVIEWER_UID}"},
  "requesterName": {"stringValue": "${REVIEWER_NAME}"},
  "requesterProfilePic": {"nullValue": null},
  "recipientId": {"stringValue": "${HELPER_UID}"},
  "recipientName": {"stringValue": "${HELPER_NAME}"},
  "postId": {"stringValue": "${HELPER_POST_ID}"},
  "postTitle": {"stringValue": "Looking for clinic recommendations"},
  "postCircleName": {"stringValue": "Medical"},
  "status": {"stringValue": "pending"},
  "createdAt": {"timestampValue": "${NOW}"},
  "chatId": {"nullValue": null}
}
EOF
)

APPROVED_REQUEST_PENDING_FIELDS=$(cat <<EOF
{
  "id": {"stringValue": "${APPROVED_REQUEST_ID}"},
  "requesterId": {"stringValue": "${HELPER_UID}"},
  "requesterName": {"stringValue": "${HELPER_NAME}"},
  "requesterProfilePic": {"nullValue": null},
  "recipientId": {"stringValue": "${REVIEWER_UID}"},
  "recipientName": {"stringValue": "${REVIEWER_NAME}"},
  "postId": {"stringValue": "${REVIEWER_POST_ID}"},
  "postTitle": {"stringValue": "Need help setting up home Wi‑Fi"},
  "postCircleName": {"stringValue": "Tech"},
  "status": {"stringValue": "pending"},
  "createdAt": {"timestampValue": "${NOW}"},
  "chatId": {"nullValue": null}
}
EOF
)

APPROVED_REQUEST_FIELDS=$(cat <<EOF
{
  "id": {"stringValue": "${APPROVED_REQUEST_ID}"},
  "requesterId": {"stringValue": "${HELPER_UID}"},
  "requesterName": {"stringValue": "${HELPER_NAME}"},
  "requesterProfilePic": {"nullValue": null},
  "recipientId": {"stringValue": "${REVIEWER_UID}"},
  "recipientName": {"stringValue": "${REVIEWER_NAME}"},
  "postId": {"stringValue": "${REVIEWER_POST_ID}"},
  "postTitle": {"stringValue": "Need help setting up home Wi‑Fi"},
  "postCircleName": {"stringValue": "Tech"},
  "status": {"stringValue": "approved"},
  "createdAt": {"timestampValue": "${NOW}"},
  "chatId": {"stringValue": "${CHAT_ID}"}
}
EOF
)

seed_doc "$HELPER_TOKEN" "messageRequests" "$PENDING_REQUEST_ID" "$PENDING_REQUEST_FIELDS"
seed_doc "$REVIEWER_TOKEN" "messageRequests" "review_demo_request_outgoing" "$OUTGOING_REQUEST_FIELDS"
seed_doc "$HELPER_TOKEN" "messageRequests" "$APPROVED_REQUEST_ID" "$APPROVED_REQUEST_PENDING_FIELDS"

CHAT_FIELDS=$(cat <<EOF
{
  "id": {"stringValue": "${CHAT_ID}"},
  "participantIds": {
    "arrayValue": {
      "values": [
        {"stringValue": "${REVIEWER_UID}"},
        {"stringValue": "${HELPER_UID}"}
      ]
    }
  },
  "postId": {"stringValue": "${REVIEWER_POST_ID}"},
  "postTitle": {"stringValue": "Need help setting up home Wi‑Fi"},
  "createdAt": {"timestampValue": "${NOW}"}
}
EOF
)

firestore_create "$REVIEWER_TOKEN" "privateChats" "$CHAT_ID" "$CHAT_FIELDS" "privateChats/${CHAT_ID}"
firestore_patch "$REVIEWER_TOKEN" \
  "${BASE_URL}/messageRequests/${APPROVED_REQUEST_ID}" \
  "{\"fields\": ${APPROVED_REQUEST_FIELDS}}" \
  "messageRequests/${APPROVED_REQUEST_ID} (approved)"

MSG1_FIELDS='{"id":{"stringValue":"review_chat_msg_1"},"text":{"stringValue":"Hi! I can help with your Wi‑Fi setup this afternoon."},"senderId":{"stringValue":"'"${HELPER_UID}"'"},"createdAt":{"timestampValue":"'"${NOW}"'"}}'
MSG2_FIELDS='{"id":{"stringValue":"review_chat_msg_2"},"text":{"stringValue":"That would be great — thank you!"},"senderId":{"stringValue":"'"${REVIEWER_UID}"'"},"createdAt":{"timestampValue":"'"${NOW}"'"}}'
MSG3_FIELDS='{"id":{"stringValue":"review_chat_msg_3"},"text":{"stringValue":"I will bring a spare router cable just in case."},"senderId":{"stringValue":"'"${HELPER_UID}"'"},"createdAt":{"timestampValue":"'"${NOW}"'"}}'

firestore_create "$HELPER_TOKEN" "privateChats/${CHAT_ID}/messages" "review_chat_msg_1" "$MSG1_FIELDS" "chat msg 1"
firestore_create "$REVIEWER_TOKEN" "privateChats/${CHAT_ID}/messages" "review_chat_msg_2" "$MSG2_FIELDS" "chat msg 2"
firestore_create "$HELPER_TOKEN" "privateChats/${CHAT_ID}/messages" "review_chat_msg_3" "$MSG3_FIELDS" "chat msg 3"

echo ""
echo "=========================================="
echo "Demo account ready for App Review"
echo "=========================================="
echo "  Email:    ${REVIEWER_EMAIL}"
echo "  Password: ${REVIEWER_PASSWORD}"
echo "  Username: ${REVIEWER_USERNAME}"
echo "  UID:      ${REVIEWER_UID}"
echo ""
echo "Pre-seeded for reviewer:"
echo "  • Feed posts (Tech + Medical circles joined)"
echo "  • Messages tab: 1 pending offer, 1 outgoing offer, 1 approved chat with messages"
echo ""
echo "IMPORTANT — do this in Firebase Console:"
echo "  1. Authentication → Users → ${REVIEWER_EMAIL}"
echo "  2. ⋯ menu → Mark email as verified"
echo "  3. Test sign-in on iPad simulator before resubmitting"
echo ""
