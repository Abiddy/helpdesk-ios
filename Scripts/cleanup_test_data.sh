#!/usr/bin/env bash
# Deletes seed + App Review demo data from the live HelpDesk Firestore project.
# Safe: only removes known test document IDs. Real user posts (UUID IDs) are left alone.
#
# Usage:
#   cd ~/Desktop/Community
#   ./Scripts/cleanup_test_data.sh

set -euo pipefail

PROJECT="${FIREBASE_PROJECT:-community-d0f50}"

delete_doc() {
  local path="$1"
  if firebase firestore:delete "$path" --recursive --force --project "$PROJECT" >/dev/null 2>&1; then
    echo "  deleted $path"
  else
    echo "  skip/missing $path"
  fi
}

echo "Cleaning test data from project: $PROJECT"
echo

echo "== users (seed) =="
for i in 1 2 3 4 5; do
  delete_doc "users/seed_user_$i"
done

echo
echo "== posts (seed + review demo) =="
for i in $(seq 0 99); do
  delete_doc "posts/seed_post_$i"
done
delete_doc "posts/review_demo_post_001"
delete_doc "posts/review_demo_post_002"

echo
echo "== helpCards (seed) =="
for i in $(seq 0 99); do
  delete_doc "helpCards/seed_card_$i"
done

echo
echo "== messageRequests (review demo) =="
delete_doc "messageRequests/review_demo_request_pending"
delete_doc "messageRequests/review_demo_request_approved"
delete_doc "messageRequests/review_demo_request_outgoing"

echo
echo "Done."
echo
echo "Optional (Firebase Console → Authentication → Users):"
echo "  - Disable or delete reviewer@helpdecks.com if you no longer need it"
echo "  - Disable Demo Helper / App Reviewer accounts if they still exist"
echo
echo "Do NOT delete the circles collection — those are your real groups."
