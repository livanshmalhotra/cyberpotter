# Cyber Potter admin panel

Web panel for staff: dashboard, content, app users, staff accounts and the audit log.
React 19 + Vite, no UI library. It talks to the API at `/v1/admin/*`.

## Run it

1. Start the API: `cd backend && npm run dev`. On first run it prints the first staff
   account (`admin@cyberpotter.local`) and a temporary password.
2. Either
   - **build once**: `cd admin && npm install && npm run build`, then open
     <http://localhost:3000/admin/> (the API serves `admin/dist`), or
   - **develop with hot reload**: `cd admin && npm run dev`, then open
     <http://localhost:5173/admin/> (Vite passes `/v1` to the API on port 3000).
3. Sign in.
   - **Easy sign-in (development, `ADMIN_EASY_LOGIN=true` in `backend/.env`, on by default):**
     email and password only. Local account: `admin@cyberpotter.local` / `admin123`.
     Passwords need 4+ characters. Set one with
     `npm run admin:password -- --email <email> --password <password>` (in `backend/`).
   - **Normal sign-in (always in production):** password → choose your own password →
     scan the QR code with an authenticator app → enter the 6-digit code. The server
     refuses to start in production with `ADMIN_EASY_LOGIN=true`.

More staff: add them under **Staff** (super admins), or from the command line:
`cd backend && npm run admin:create -- --email name@example.org --name "Name" --role content`.

## Pages and who sees them

| Page | Roles |
|---|---|
| Dashboard (7/30/90-day figures, India time) | all |
| Content: list, filters, editor with languages, audience, preview, publish/schedule/withdraw | read: all · change: super, content |
| App users: search, suspend, reactivate, delete | read: super, expert · change: super |
| Staff: add, change role, reset password or 2-step, turn off | super |
| Audit log | super |
| My account: change password | all |

The server checks every permission. The panel only hides what a role can't use.

## Notes

- The staff token is kept in `sessionStorage`. Closing the browser signs you out, and the server ends sessions after 12 hours.
- Routes are hash-based (`#/content/a_kyc`), so the panel works as plain static files at `/admin/` or on S3/CloudFront.
- Over plain `http`, use `localhost`. The API's security headers ask browsers to upgrade requests to `https`, so `http://<LAN IP>:3000/admin/` may not load its files.
