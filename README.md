# M321 Topic 5.1 - Authentication, Authorization and SSO

Demo: a Spring Boot app signs users in through an identity provider (Zitadel) using
OpenID Connect (authorization code + PKCE) and exposes a REST API protected by OAuth 2.0
access tokens (JWT). A second copy of the app demonstrates single sign-on.

The Zitadel setup is adapted from Zitadel's example Compose files (see the Zitadel repo for the license).
Local development only: plain HTTP, example credentials.

## Prerequisites (versions used)

| Tool | Version |
|---|---|
| Docker | 29.8.1 |
| Docker Compose | 5.5.1 |
| Java | 21 |
| Maven | 3.9 |
| Zitadel | v4.16.0 (pinned in `.env.example`) |
| Spring Boot | 3.5.16 |
| `curl`, `jq`, `openssl` | any recent version |

Ports 8080 (Zitadel), 8081 (app1) and 8082 (app2) must be free.

## Start

```sh
# 1. Zitadel
cp .env.example .env
#    replace every CHANGE_ME in .env:
openssl rand -hex 16      # ZITADEL_MASTERKEY and POSTGRES_ADMIN_PASSWORD
openssl rand -base64 32   # LOGIN_SESSION_COOKIE_SECRET
docker compose up -d      # wait until all containers are healthy

# 2. Demo project, apps and users in Zitadel (writes apps.env)
./scripts/setup.sh

# 3. Apps (one terminal each)
./scripts/run-app.sh app1   # http://localhost:8081
./scripts/run-app.sh app2   # http://localhost:8082
```

Test user: `alice` / `Alice-Demo-1234!` (created by `setup.sh`).
Zitadel console: http://localhost:8080/ui/console (admin login: see the Zitadel docs for your version).

## Tests

**Test 1 - protected access with and without valid credentials (automated)**

```sh
./scripts/test.sh     # needs app1 running
```

Checks: public page open; protected page redirects to the IdP using code + PKCE; API returns 401
without a token, with a garbage token, with a tampered signature and with a token for another
audience; API returns 200 with a valid access token.

**Test 2 - browser login and SSO (manual)**

1. Open http://localhost:8081/protected: you are redirected to Zitadel, log in as `alice`,
   you land on the protected page showing your name and `sub`.
2. Open http://localhost:8081/tokens: ID token and access token side by side.
3. Open http://localhost:8082/protected (app2, different client): no login prompt, you are signed in.
4. Log out in app1 (`/` -> Logout; this also ends the Zitadel session), then open app1 `/protected`:
   the login prompt appears again. (app2 keeps its own local session until it expires: logout is not
   propagated to the other app in this demo.)

## Reset (deletes all Zitadel data)

```sh
docker compose down -v && docker compose up -d && ./scripts/setup.sh
```

Do this after changing the domain, port, master key or Postgres password.

## Layout

- `docker-compose.yml`, `.env.example` - Zitadel, Login UI, Postgres, Traefik
- `scripts/` - `setup.sh`, `run-app.sh`, `test.sh`
- `demo-app/` - Spring Boot app (`SecurityConfig` holds the two filter chains: web login and API)
