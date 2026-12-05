#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

BASE=${ZITADEL_URL:-http://localhost:8080}
PAT=$(docker compose exec -T zitadel-login cat /zitadel/bootstrap/admin.pat | tr -d '\r\n')

api() {
  curl -sf -X "$1" "$BASE$2" -H "Authorization: Bearer $PAT" -H 'Content-Type: application/json' ${3:+-d "$3"}
}
eq() {
  jq -nc --arg k "$1" --arg f "$2" --arg v "$3" '{queries:[{($k):{($f):$v,method:"TEXT_QUERY_METHOD_EQUALS"}}]}'
}

PROJECT_ID=$(api POST /management/v1/projects/_search "$(eq nameQuery name sso-demo)" | jq -r '.result[0].id // empty')
if [ -z "$PROJECT_ID" ]; then
  PROJECT_ID=$(api POST /management/v1/projects '{"name":"sso-demo","projectRoleAssertion":true}' | jq -r .id)
  echo "created project sso-demo ($PROJECT_ID)"
else
  echo "project sso-demo exists ($PROJECT_ID)"
fi

app_id() { api POST "/management/v1/projects/$PROJECT_ID/apps/_search" "$(eq nameQuery name "$1")" | jq -r '.result[0].oidcConfig.clientId // empty'; }
create_app() {
  local cid; cid=$(app_id "$1")
  if [ -n "$cid" ]; then echo "app $1 exists" >&2; echo "$cid"; return; fi
  echo "created app $1" >&2
  api POST "/management/v1/projects/$PROJECT_ID/apps/oidc" "$(jq -nc --arg n "$1" --arg p "$2" '{
    name:$n,
    redirectUris:["http://localhost:\($p)/login/oauth2/code/zitadel"],
    postLogoutRedirectUris:["http://localhost:\($p)/"],
    responseTypes:["OIDC_RESPONSE_TYPE_CODE"],
    grantTypes:["OIDC_GRANT_TYPE_AUTHORIZATION_CODE"],
    appType:"OIDC_APP_TYPE_WEB",
    authMethodType:"OIDC_AUTH_METHOD_TYPE_NONE",
    accessTokenType:"OIDC_TOKEN_TYPE_JWT",
    devMode:true
  }')" | jq -r .clientId
}
APP1=$(create_app app1 8081)
APP2=$(create_app app2 8082)

if [ -z "$(api POST /management/v1/users/_search "$(eq userNameQuery userName alice)" | jq -r '.result[0].id // empty')" ]; then
  api POST /management/v1/users/human/_import '{
    "userName":"alice",
    "profile":{"firstName":"Alice","lastName":"Demo","displayName":"Alice Demo"},
    "email":{"email":"alice@example.com","isEmailVerified":true},
    "password":"Alice-Demo-1234!",
    "passwordChangeRequired":false
  }' >/dev/null
  echo "created user alice"
else
  echo "user alice exists"
fi


TESTER_ID=$(api POST /management/v1/users/_search "$(eq userNameQuery userName api-tester)" | jq -r '.result[0].id // empty')
if [ -z "$TESTER_ID" ]; then
  TESTER_ID=$(api POST /management/v1/users/machine '{"userName":"api-tester","name":"API tester","accessTokenType":"ACCESS_TOKEN_TYPE_JWT"}' | jq -r .userId)
  echo "created service user api-tester"
fi
SECRET_JSON=$(api PUT "/management/v1/users/$TESTER_ID/secret" '{}')

cat > apps.env <<EOT
ZITADEL_ISSUER=$BASE
ZITADEL_PROJECT_ID=$PROJECT_ID
APP1_CLIENT_ID=$APP1
APP2_CLIENT_ID=$APP2
TESTER_CLIENT_ID=$(jq -r .clientId <<<"$SECRET_JSON")
TESTER_CLIENT_SECRET=$(jq -r .clientSecret <<<"$SECRET_JSON")
EOT
echo "wrote apps.env"
echo "login user: alice / Alice-Demo-1234!"
