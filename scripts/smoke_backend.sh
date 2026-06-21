#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${BASE_URL:-http://localhost:8000}"
ADMIN_USERNAME="${ADMIN_USERNAME:-admin}"
ADMIN_PASSWORD="${ADMIN_PASSWORD:-tommy-admin}"
STAMP="$(date +%s)"
PHONE="+777${STAMP: -7}"
EMAIL="smoke-$STAMP@example.com"
PASSWORD="smoke-pass-2026"

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT
cookie_jar="$tmpdir/admin.cookies"
review_file="$tmpdir/review.png"
certificate_file="$tmpdir/certificate.pdf"

json_get() {
  local key="$1"
  python3 -c 'import json,sys; print(json.load(sys.stdin).get(sys.argv[1], ""))' "$key"
}

json_assert() {
  local path="$1"
  local expected="$2"
  python3 -c '
import json
import sys

data = json.load(sys.stdin)
path, expected = sys.argv[1], sys.argv[2]
value = data
for part in path.split("."):
    value = value[part]
if str(value) != expected:
    raise SystemExit(f"Expected {path}={expected!r}, got {value!r}")
  ' "$path" "$expected"
}

python3 - "$review_file" <<'PY'
import base64
import sys

png = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/p9sAAAAASUVORK5CYII="
with open(sys.argv[1], "wb") as file:
    file.write(base64.b64decode(png))
PY

echo "Health:"
curl -sS -f "$BASE_URL/health"
echo

echo "Products:"
curl -sS -f "$BASE_URL/api/v1/products"
echo

echo "Register client:"
register_response="$(
  curl -sS -f -X POST "$BASE_URL/api/v1/auth/register" \
    -H 'Content-Type: application/json' \
    -d "{
      \"full_name\": \"Нургалым Сабитов\",
      \"phone\": \"$PHONE\",
      \"email\": \"$EMAIL\",
      \"city\": \"Алматы\",
      \"password\": \"$PASSWORD\"
    }"
)"
echo "$register_response"
token="$(json_get access_token <<<"$register_response")"
echo

echo "Wrong password rejected:"
wrong_login_status="$(
  curl -sS -o /dev/null -w "%{http_code}" -X POST "$BASE_URL/api/v1/auth/login" \
    -H 'Content-Type: application/json' \
    -d "{\"phone\": \"$PHONE\", \"password\": \"wrong-password\"}"
)"
echo "$wrong_login_status"
if [[ "$wrong_login_status" != "401" ]]; then
  echo "Expected wrong password to return 401" >&2
  exit 1
fi
echo

echo "Login client:"
login_response="$(
  curl -sS -f -X POST "$BASE_URL/api/v1/auth/login" \
    -H 'Content-Type: application/json' \
    -d "{\"phone\": \"$PHONE\", \"password\": \"$PASSWORD\"}"
)"
echo "$login_response"
token="$(json_get access_token <<<"$login_response")"
echo

echo "Unauthenticated my warranties:"
unauth_warranties_status="$(curl -sS -o /dev/null -w "%{http_code}" "$BASE_URL/api/v1/me/warranties")"
echo "$unauth_warranties_status"
if [[ "$unauth_warranties_status" != "401" ]]; then
  echo "Expected /api/v1/me/warranties without token to return 401" >&2
  exit 1
fi
echo

echo "Create email verification:"
verification_response="$(
  curl -sS -f -X POST "$BASE_URL/api/v1/email-verifications" \
    -H 'Content-Type: application/json' \
    -d "{\"email\": \"$EMAIL\"}"
)"
echo "$verification_response"
verification_id="$(json_get id <<<"$verification_response")"
verification_code="$(json_get dev_code <<<"$verification_response")"
echo

echo "Confirm email verification:"
curl -sS -f -X POST "$BASE_URL/api/v1/email-verifications/confirm" \
  -H 'Content-Type: application/json' \
  -d "{
    \"id\": \"$verification_id\",
    \"email\": \"$EMAIL\",
    \"code\": \"$verification_code\"
  }"
echo

echo "Upload review image to PostgreSQL:"
upload_response="$(
  curl -sS -f -X POST "$BASE_URL/api/v1/uploads" \
    -H "Authorization: Bearer $token" \
    -F "file=@$review_file;type=image/png"
)"
echo "$upload_response"
review_file_id="$(json_get file_id <<<"$upload_response")"
echo

create_warranty() {
  local serial="$1"
  curl -sS -f -X POST "$BASE_URL/api/v1/warranties" \
    -H 'Content-Type: application/json' \
    -H "Authorization: Bearer $token" \
    -d "{
      \"email_verification_id\": \"$verification_id\",
      \"product_sku\": \"ARIKO-HD-X8\",
      \"product_name\": \"Перфораторы\",
      \"brand\": \"ARIKO\",
      \"serial_number\": \"$serial\",
      \"marketplace\": \"Ozon\",
      \"purchase_city\": \"Алматы\",
      \"purchase_date\": \"2026-06-01\",
      \"review_file_id\": \"$review_file_id\"
    }"
}

echo "Create warranty:"
warranty_response="$(create_warranty "ARIKO-HD-X8-$STAMP")"
echo "$warranty_response"
warranty_id="$(json_get id <<<"$warranty_response")"
json_assert status submitted <<<"$warranty_response"
echo

echo "Admin without session:"
admin_unauth_status="$(curl -sS -o /dev/null -w "%{http_code}" "$BASE_URL/admin")"
echo "$admin_unauth_status"
if [[ "$admin_unauth_status" != "401" ]]; then
  echo "Expected /admin without session to return 401" >&2
  exit 1
fi
echo

echo "Admin login:"
admin_login_status="$(
  curl -sS -o /dev/null -w "%{http_code}" -c "$cookie_jar" -X POST "$BASE_URL/admin/login" \
    --data-urlencode "username=$ADMIN_USERNAME" \
    --data-urlencode "password=$ADMIN_PASSWORD"
)"
echo "$admin_login_status"
if [[ "$admin_login_status" != "303" ]]; then
  echo "Expected admin login to return 303" >&2
  exit 1
fi
echo

echo "Admin list with session:"
curl -sS -f -b "$cookie_jar" "$BASE_URL/admin" | python3 -c 'import sys; data=sys.stdin.read(); print("Tommy Ariko Admin" in data)'
echo

echo "Approve warranty in admin:"
curl -sS -f -X POST -b "$cookie_jar" \
  --data-urlencode 'note=Гарантия выдана администратором smoke test.' \
  "$BASE_URL/admin/warranties/$warranty_id/approve" >/dev/null
approved_response="$(
  curl -sS -f -H "Authorization: Bearer $token" "$BASE_URL/api/v1/warranties/$warranty_id"
)"
echo "$approved_response"
json_assert status approved <<<"$approved_response"
certificate_file_id="$(json_get certificate_file_id <<<"$approved_response")"
warranty_number="$(json_get warranty_number <<<"$approved_response")"
if [[ -z "$certificate_file_id" || "$certificate_file_id" == "None" || -z "$warranty_number" || "$warranty_number" == "None" ]]; then
  echo "Expected approved warranty to have certificate_file_id and warranty_number" >&2
  exit 1
fi
echo

echo "Download PDF certificate:"
curl -sS -f -H "Authorization: Bearer $token" "$BASE_URL/api/v1/files/$certificate_file_id" -o "$certificate_file"
if [[ "$(head -c 4 "$certificate_file")" != "%PDF" ]]; then
  echo "Expected certificate download to be a PDF" >&2
  exit 1
fi
echo "%PDF"
echo

echo "Download PDF certificate by warranty:"
curl -sS -f -H "Authorization: Bearer $token" "$BASE_URL/api/v1/warranties/$warranty_id/certificate" -o "$certificate_file"
if [[ "$(head -c 4 "$certificate_file")" != "%PDF" ]]; then
  echo "Expected warranty certificate endpoint to return a PDF" >&2
  exit 1
fi
echo "%PDF"
echo

echo "Create warranty for rejection:"
reject_response="$(create_warranty "ARIKO-HD-X8-REJECT-$STAMP")"
echo "$reject_response"
reject_id="$(json_get id <<<"$reject_response")"
echo

echo "Reject warranty in admin:"
curl -sS -f -X POST -b "$cookie_jar" \
  --data-urlencode 'note=Артикул не прошел проверку.' \
  "$BASE_URL/admin/warranties/$reject_id/reject" >/dev/null
rejected_response="$(
  curl -sS -f -H "Authorization: Bearer $token" "$BASE_URL/api/v1/warranties/$reject_id"
)"
echo "$rejected_response"
json_assert status rejected <<<"$rejected_response"
json_assert rejection_reason "Артикул не прошел проверку." <<<"$rejected_response"
echo

echo "My warranties:"
curl -sS -f -H "Authorization: Bearer $token" "$BASE_URL/api/v1/me/warranties"
echo

echo "Create audience lead:"
curl -sS -f -X POST "$BASE_URL/api/v1/audience/leads" \
  -H 'Content-Type: application/json' \
  -d "{
    \"full_name\": \"Нургалым Сабитов\",
    \"phone\": \"$PHONE\",
    \"email\": \"$EMAIL\",
    \"source\": \"waitlist\",
    \"interest\": \"B2B поставки\"
  }"
echo

echo "Audience summary:"
curl -sS -f "$BASE_URL/api/v1/audience/summary"
echo
