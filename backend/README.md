# Cyber Potter API

Backend for the Cyber Potter app. NestJS 11, PostgreSQL 16 (Prisma), Redis.
This is **Sprint 1** of the backend implementation plan: sign-in and profile.

## Run it

You need Node.js 22 or newer. Nothing else: no Docker, no PostgreSQL install,
no passwords.

```
cd backend
npm install
npm run dev
```

`npm run dev`:
- creates `.env` with new random keys the first time
- starts a local PostgreSQL 16 on port 5433 (data in `.data/pg`)
- applies the database migrations
- starts the API on http://localhost:3000 and reloads it when you save a file

Open http://localhost:3000/docs to see every endpoint and try them in the browser.

In development no SMS is sent. The code is printed in the server log and, because
`OTP_DEV_ECHO=true`, returned as `devCode` in the response so the demo app can show it.

## Commands

| Command | What it does |
|---|---|
| `npm run dev` | Local database + API with reload |
| `npm test` | Unit tests (rules shared with the app: names, phones, institute search, settings checks) |
| `npm run test:e2e` | End-to-end tests against a temporary real PostgreSQL |
| `npm run lint`, `npm run typecheck` | Code checks |
| `npm run openapi` | Writes `openapi.yaml`, used to generate the app's Dart client |
| `npm run db:studio` | Browse the local database |

## Endpoints (Sprint 1)

| Endpoint | Purpose |
|---|---|
| `POST /v1/auth/otp/request` | Send a 6-digit code. 30 s between sends, 4 per 15 minutes per number, 20 per IP |
| `POST /v1/auth/otp/verify` | Check the code and sign in. **Name required**; creates the account on first sign-in |
| `POST /v1/auth/refresh` | New tokens. Refresh tokens rotate; replaying an old one signs that device out |
| `POST /v1/auth/logout` | Sign out this device |
| `POST /v1/devices` | Register a phone, guest or signed in (for push alerts later) |
| `GET /v1/me`, `PATCH /v1/me` | Profile, setup answers, Senior Safety Mode, text size |
| `PUT /v1/me/institute` | Institute from suggestions, or a typed name. Required; cannot be removed |
| `GET /v1/institutes/suggest?q=&category=` | Institute dropdown: Google Places (India only), or the demo list with no key |
| `POST /v1/me/guardian-consent`, `/confirm`, `DELETE` | Under-18s: code sent to the parent or guardian |
| `GET /v1/me/export` | Download all personal data |
| `DELETE /v1/me` | Delete the account: every device signed out, personal data erased |
| `GET /health/live`, `/health/ready` | Load balancer checks |

Errors always look like `{ "error": { "code": "OTP_EXPIRED", "message": "That code has expired. ..." } }`.
Messages are plain language and match the app's wording, so the app can show them as-is.

## How personal data is protected

- Phone numbers are stored encrypted (AES-256-GCM) plus a keyed hash for lookup. Logs only ever show `+91 98••• ••210`.
- OTP codes are never stored in the database: only a keyed hash, in Redis, for 5 minutes, deleted once used.
- Access tokens last 15 minutes; every request also checks the session, so sign-out and deletion apply at once.
- The server refuses to start in production with demo options on (`OTP_DEV_ECHO`, console SMS, no Redis).

## Going live: what's still needed

| Setting | Where it comes from |
|---|---|
| `SMS_PROVIDER=msg91`, `MSG91_AUTH_KEY`, `MSG91_OTP_TEMPLATE_ID`, `MSG91_GUARDIAN_TEMPLATE_ID` | MSG91 account, after DLT registration of the sender ID and both templates |
| `GOOGLE_PLACES_API_KEY` | Google Cloud project with Places API (New), key restricted to this server |
| `REDIS_URL` | AWS ElastiCache |
| `DATABASE_URL` | AWS RDS PostgreSQL 16 |
| Keys (`JWT_SECRET`, `PHONE_ENC_KEY`, `PHONE_HASH_KEY`, `OTP_SECRET`) | AWS Secrets Manager. Never reuse the development keys |
| `TRUST_PROXY=1` | Behind the AWS load balancer |

Also: `Dockerfile` (production image), `docker-compose.yml` (optional PostgreSQL + Redis in Docker),
`.github/workflows/ci.yml` (lint, type check, tests, OpenAPI check).

Not built yet (later sprints): content, search, chatbot, Ask an Expert, admin panel and staff login,
push notifications, analytics, the background worker, and Terraform for AWS.
