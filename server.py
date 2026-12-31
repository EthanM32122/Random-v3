import json, os, sys, mimetypes, urllib.parse
from http.server import HTTPServer, SimpleHTTPRequestHandler
from pathlib import Path

ROOT = Path(__file__).resolve().parent
PORT = int(os.environ.get("PORT", "8080"))

# Minimal mock data so the UI can boot. Adjust as needed.
MOCK_USER = {
    "id": 1,
    "username": "Player",
    "email": "player@example.com",
    "role": "Member",
    "tokens": 500,
    "diamonds": 100,
    "crystals": 10,
    "exp": 0,
    "blooks": {},
    "items": [],
    "badges": [],
    "banners": [],
    "emotes": [],
    "titles": [],
    "fonts": [],
    "friends": [],
    "clans": [],
    "settings": {},
    "misc": {},
    "otpEnabled": False,
    "verified": True,
    "readRules": True,
    "avatar": None,
    "banner": None,
    "color1": None,
    "color2": None,
    "font": None,
    "title": None,
    "createdAt": "2026-01-01T00:00:00.000Z"
}

def json_bytes(obj, status=200):
    b = json.dumps(obj).encode("utf-8")
    return status, b, "application/json; charset=utf-8"

class Handler(SimpleHTTPRequestHandler):
    def translate_path(self, path):
        # serve files from ROOT
        path = urllib.parse.urlsplit(path).path
        path = urllib.parse.unquote(path)
        if path == "/Random-v3" or path.startswith("/Random-v3/"):
            path = path[len("/Random-v3"):] or "/"
        if path == "/":
            path = "/index.html"
        # prevent traversal
        parts = [p for p in path.lstrip("/").split("/") if p not in ("", ".", "..")]
        return str(ROOT.joinpath(*parts))

    def _send(self, status, body=b"", content_type="application/json; charset=utf-8", extra_headers=None):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Credentials", "true")
        if extra_headers:
            for k,v in extra_headers.items():
                self.send_header(k, v)
        self.end_headers()
        if body:
            self.wfile.write(body)

    def _read_json(self):
        length = int(self.headers.get("Content-Length", "0") or "0")
        raw = self.rfile.read(length) if length else b""
        if not raw:
            return {}
        try:
            return json.loads(raw.decode("utf-8"))
        except Exception:
            return {}

    def do_OPTIONS(self):
        self.send_response(204)
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET,POST,PATCH,PUT,DELETE,OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type, Authorization, X-Requested-With")
        self.send_header("Access-Control-Max-Age", "86400")
        self.end_headers()

    def do_GET(self):
        self._route("GET")
    def do_POST(self):
        self._route("POST")
    def do_PATCH(self):
        self._route("PATCH")
    def do_PUT(self):
        self._route("PUT")
    def do_DELETE(self):
        self._route("DELETE")

    def _route(self, method):
        parsed = urllib.parse.urlsplit(self.path)
        path = parsed.path
        if path == "/Random-v3" or path.startswith("/Random-v3/"):
            path = path[len("/Random-v3"):] or "/"
        qs = urllib.parse.parse_qs(parsed.query)

        if path == "/data/emojis.json":
            return self._send(*json_bytes([]))

        # Socket.IO / Engine.IO minimal stub (polling)
        if path.startswith("/socket.io"):
            eio = qs.get("EIO", [""])[0]
            transport = qs.get("transport", [""])[0]
            sid = qs.get("sid", [None])[0]
            if method == "GET" and transport == "polling" and not sid:
                # Engine.IO OPEN packet + Socket.IO CONNECT packet for default namespace
                payload = '0{"sid":"mock_sid","upgrades":[],"pingInterval":25000,"pingTimeout":20000,"maxPayload":1000000}' + '40{"sid":"mock_sid2"}'
                body = payload.encode("utf-8")
                return self._send(200, body, "text/plain; charset=UTF-8")
            if method == "POST" and transport == "polling":
                # accept messages, return ok
                _ = self._read_json() if False else None
                length = int(self.headers.get("Content-Length","0") or "0")
                if length: self.rfile.read(length)
                return self._send(200, b"ok", "text/plain; charset=UTF-8")
            if method == "GET" and transport == "polling" and sid:
                # ping interval noop (timeout-ish) - return NOOP packet '6'
                return self._send(200, b"6", "text/plain; charset=UTF-8")
            return self._send(200, b"ok", "text/plain; charset=UTF-8")

        # API mock routes
        if path == "/api/users/me":
            # Return a mock logged-in user so the app can load the dashboard.
            # Change to 401 if you want to test the logged-out/login flow.
            return self._send(*json_bytes(MOCK_USER))
        if path.startswith("/api/users/") and method == "GET":
            # /api/users/:id or /api/users/transactions
            if path == "/api/users/transactions":
                return self._send(*json_bytes({"transactions": [], "count": 0}))
            username = path.rsplit("/",1)[-1]
            return self._send(*json_bytes({**MOCK_USER, "id": 2, "username": username}))
        if path == "/api/users/read-rules" and method in ("PATCH","POST"):
            return self._send(*json_bytes({"success": True}))

        if path == "/api/friends":
            return self._send(*json_bytes({"friends": [], "friendedBy": [], "blocked": []}))
        if path.startswith("/api/friends/"):
            return self._send(*json_bytes({"success": True}))

        if path == "/api/auth/login" and method == "POST":
            body = self._read_json()
            user = {**MOCK_USER, "username": body.get("username", "Player")}
            return self._send(*json_bytes({"token": "mock-token", "user": user}))
        if path == "/api/auth/register" and method == "POST":
            body = self._read_json()
            user = {**MOCK_USER, "username": body.get("username", "Player")}
            return self._send(*json_bytes({"token": "mock-token", "user": user}))
        if path == "/api/auth/logout":
            return self._send(*json_bytes({"success": True}))
        if path.startswith("/api/auth/"):
            return self._send(*json_bytes({"success": True, "token": "mock-token"}))

        if path == "/api/data/products":
            return self._send(*json_bytes([]))
        if path == "/api/data/subscriptions":
            return self._send(*json_bytes([]))
        if path == "/api/data/boosters":
            return self._send(*json_bytes({"boosters": []}))
        if path.startswith("/api/data/"):
            # generic cached data endpoint: /api/data/<key>
            key = path.rsplit("/",1)[-1]
            # common shapes
            defaults = {
                "badges": [], "banners": [], "blooks": [], "emojis": [], "fonts": [],
                "items": [], "packs": [], "rarities": [], "titles": [], "titles.json": [],
                "weeklyShop": {"items": []}, "news": [], "chat": {"rooms": []}
            }
            return self._send(*json_bytes(defaults.get(key, [])))

        if path == "/api/leaderboard":
            return self._send(*json_bytes({"leaderboard": []}))
        if path == "/api/news":
            return self._send(*json_bytes({"news": []}))
        if path.startswith("/api/news/"):
            return self._send(*json_bytes({"id": 1, "title": "Mock News", "body": "This is a local mock backend.", "createdAt": "2026-01-01T00:00:00.000Z"}))

        if path == "/api/market/open-pack" and method == "POST":
            return self._send(*json_bytes({"blook": {"id": 1, "name": "Mock Blook", "rarity": "Common"}, "isNew": True, "tokens": 499}))
        if path.startswith("/api/market/"):
            return self._send(*json_bytes({"success": True}))

        if path == "/api/auctions":
            return self._send(*json_bytes({"auctions": []}))
        if path.startswith("/api/auctions"):
            return self._send(*json_bytes({"success": True, "auctions": []}))

        if path == "/api/blooks/sell-blooks":
            return self._send(*json_bytes({"success": True, "tokens": 500}))
        if path == "/api/giveaways":
            return self._send(*json_bytes({"giveaways": []}))
        if path == "/api/giveaways/count":
            return self._send(*json_bytes({"count": 0}))
        if path.startswith("/api/giveaways"):
            return self._send(*json_bytes({"giveaways": [], "count": 0}))

        if path.startswith("/api/stripe/"):
            return self._send(*json_bytes({"success": True, "products": [], "subscriptions": [], "stores": [], "url": ""}))
        if path.startswith("/api/discord/"):
            return self._send(*json_bytes({"url": "https://example.invalid", "success": True}))
        if path.startswith("/api/settings"):
            return self._send(*json_bytes({"success": True}))
        if path.startswith("/api/cosmetics"):
            return self._send(*json_bytes({"success": True}))
        if path.startswith("/api/b2/"):
            return self._send(*json_bytes({"success": True, "url": ""}))
        if path.startswith("/api/referral"):
            return self._send(*json_bytes({"success": True, "referrals": []}))
        if path == "/api" or path == "/api/":
            return self._send(*json_bytes({"ok": True, "name": "mock-blacket-backend"}))

        if path.startswith("/api/"):
            # generic fallback
            if method == "GET":
                return self._send(*json_bytes({}))
            return self._send(*json_bytes({"success": True}))

        # Static files / SPA fallback
        fs_path = Path(self.translate_path(path))
        if fs_path.is_file():
            ctype = mimetypes.guess_type(str(fs_path))[0] or "application/octet-stream"
            body = fs_path.read_bytes()
            return self._send(200, body, ctype)

        # SPA fallback for client-side routes
        index = ROOT / "index.html"
        if index.is_file():
            return self._send(200, index.read_bytes(), "text/html; charset=utf-8")

        return self._send(404, b"Not found", "text/plain; charset=utf-8")

    def log_message(self, fmt, *args):
        sys.stdout.write("%s - %s\n" % (self.address_string(), fmt % args))

if __name__ == "__main__":
    mimetypes.add_type("application/javascript", ".js")
    mimetypes.add_type("text/css", ".css")
    mimetypes.add_type("image/svg+xml", ".svg")
    mimetypes.add_type("font/ttf", ".ttf")
    server = HTTPServer(("127.0.0.1", PORT), Handler)
    print(f"Mock Blacket server running at http://127.0.0.1:{PORT}")
    print("Serving:", ROOT)
    print("Press Ctrl+C to stop.")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
