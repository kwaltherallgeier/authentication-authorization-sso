#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f apps.env ] || { echo "apps.env missing - run ./scripts/setup.sh first" >&2; exit 1; }
set -a; source apps.env; set +a

case "${1:-}" in
  app1) export APP_NAME=app1 APP_PORT=8081 CLIENT_ID=$APP1_CLIENT_ID ;;
  app2) export APP_NAME=app2 APP_PORT=8082 CLIENT_ID=$APP2_CLIENT_ID ;;
  *) echo "usage: $0 app1|app2" >&2; exit 1 ;;
esac
cd demo-app && exec mvn -q spring-boot:run
