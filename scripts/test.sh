#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."
set -a; source apps.env; set +a

APP=${APP_URL:-http://localhost:8081}
pass=0; fail=0
check() {
  if [ "$2" = "$3" ]; then echo "PASS  $1 (expected $2, got $3)"; pass=$((pass+1))
  else echo "FAIL  $1 (expected $2, got $3)"; fail=$((fail+1)); fi
}
status() { curl -s -o /dev/null -w '%{http_code}' "$@"; }

echo "== Test 1a: access without login =="
check "GET /public (open)"                         200 "$(status "$APP/public")"
check "GET /protected redirects to login"          302 "$(status "$APP/protected")"
LOC=$(curl -s -o /dev/null -w '%{redirect_url}' "$APP/protected")
LOC2=$(curl -s -o /dev/null -w '%{redirect_url}' "$LOC")
echo "      IdP authorize URL: ${LOC2:0:120}..."
case "$LOC2" in
  "$ZITADEL_ISSUER"/oauth/v2/authorize*) check "browser is sent to the IdP" yes yes ;;
  *) check "browser is sent to the IdP" yes no ;;
esac
case "$LOC2" in
  *response_type=code*code_challenge_method=S256*|*code_challenge_method=S256*response_type=code*) check "uses authorization code + PKCE (S256)" yes yes ;;
  *) check "uses authorization code + PKCE (S256)" yes no ;;
esac
check "GET /api/data without token"                401 "$(status "$APP/api/data")"
check "GET /api/data with garbage token"           401 "$(status -H 'Authorization: Bearer abc.def.ghi' "$APP/api/data")"

echo "== Test 1b: access with a valid access token (service user, client credentials) =="
TOKEN=$(curl -s -X POST "$ZITADEL_ISSUER/oauth/v2/token" \
  -u "$TESTER_CLIENT_ID:$TESTER_CLIENT_SECRET" \
  -d grant_type=client_credentials \
  -d "scope=openid urn:zitadel:iam:org:project:id:$ZITADEL_PROJECT_ID:aud" | jq -r .access_token)
check "obtained a JWT access token"                3 "$(awk -F. '{print NF}' <<<"$TOKEN")"
check "GET /api/data with valid token"             200 "$(status -H "Authorization: Bearer $TOKEN" "$APP/api/data")"
curl -s -H "Authorization: Bearer $TOKEN" "$APP/api/data"; echo

echo "== Test 1c: failure case - tampered token =="
SIG=${TOKEN##*.}; FIRST=${SIG:0:1}; NEW=A; [ "$FIRST" = A ] && NEW=B
BAD="${TOKEN%.*}.$NEW${SIG:1}"
check "GET /api/data with tampered signature"      401 "$(status -H "Authorization: Bearer $BAD" "$APP/api/data")"

echo "== Test 1d: failure case - valid token for another audience =="
TOKEN2=$(curl -s -X POST "$ZITADEL_ISSUER/oauth/v2/token" -u "$TESTER_CLIENT_ID:$TESTER_CLIENT_SECRET" \
  -d grant_type=client_credentials -d "scope=openid" | jq -r .access_token)
check "GET /api/data with token lacking our aud"   401 "$(status -H "Authorization: Bearer $TOKEN2" "$APP/api/data")"

echo; echo "Result: $pass passed, $fail failed"; [ "$fail" -eq 0 ]
