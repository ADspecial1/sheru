"""Stand-in for Firestore players/{uid} on 127.0.0.1:8080, same owner-only rule. For the login test:
  python3 tools/fake_firestore.py &   (stop it afterwards)
  firebase emulators:exec --only auth --project demo-sheru "godot --headless --path . -- --screen=menu --emulator --demo=account"
"""
import base64, json
from http.server import BaseHTTPRequestHandler, HTTPServer
DB = {}

class H(BaseHTTPRequestHandler):
    def _go(self):
        uid = self.path.split("?")[0].rsplit("/", 1)[-1]
        body = self.rfile.read(int(self.headers.get("Content-Length") or 0))
        try:
            p = self.headers["Authorization"].split(".")[1]
            me = json.loads(base64.urlsafe_b64decode(p + "=" * (-len(p) % 4)))["user_id"]
        except Exception:
            me = None
        code, out = 200, {}
        if me != uid:
            code, out = 403, {"error": {"status": "PERMISSION_DENIED"}}
        elif self.command == "PATCH":
            DB[uid] = out = json.loads(body)
        elif self.command == "DELETE":
            DB.pop(uid, None)
        elif uid in DB:
            out = DB[uid]
        else:
            code, out = 404, {"error": {"status": "NOT_FOUND"}}
        print(self.command, uid[:6], code, flush=True)
        b = json.dumps(out).encode()
        self.send_response(code); self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
    do_GET = do_PATCH = do_DELETE = _go
    def log_message(self, *a): pass

HTTPServer(("127.0.0.1", 8080), H).serve_forever()
