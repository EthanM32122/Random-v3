# Blacket (frontend dump) + local backend + admin panel

This folder contains the front-end assets downloaded from https://blacket.srn73.com/ (built/minified; no source maps published) plus a local backend so it can run.

## Run (Windows)
1. Double-click `run-server.bat`
2. Open http://localhost:8080/
3. Admin panel: http://localhost:8080/admin.html

## GitHub Pages demo
The landing page is configured for https://ethanm32122.github.io/Random-v3/. GitHub Pages only serves static files, so account actions and live multiplayer features require the local server.

## Admin panel (only Ethan32)
- Only the account with username **`Ethan32`** can use admin API actions.
- The server enforces this (non-admin users get `403` even if they call the endpoints directly).
- Admin actions available:
  - Add tokens
  - Add diamonds
  - Add/remove blooks (by name) to a user
  - Ban / Unban account
  - Mute / Unmute chat
  - Delete account
- Create/login as `Ethan32` in the admin page (or via `/api/auth/register` then login) to gain access.

## Trading (local backend)
Simple trading endpoints were added (local DB-backed):
- `GET /api/trading/trades` (auth)
- `POST /api/trading/create` `{to,giveBlook,giveAmount,wantBlook,wantAmount}` (auth)
- `POST /api/trading/accept` `{id}` (auth, recipient)
- `POST /api/trading/decline` `{id}` (auth)
- `POST /api/trading/cancel` `{id}` (auth)

Note: the original game’s real trading UI may use different internal socket/events not exposed in this static dump; this backend provides a working local trading system + API.

## Security / speed notes (local)
- Passwords are hashed (SHA-256 + salt) in local DB (`data/db.json`).
- Session tokens are random and stored server-side in `data/db.json`.
- Basic per-IP rate limiting is enabled.
- Path traversal protection for static file serving.
- Static assets served with cache headers for faster reloads.
- This is still a local/mock backend, not the original production backend. For real security you’d need HTTPS, proper auth hardening, CSRF protections (if cookie-based), audit logging, and full server-side validation across all real game endpoints.

## Data
Local state is stored in `data/db.json` (users, sessions, bans, mutes, trades).
