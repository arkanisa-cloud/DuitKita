#!/usr/bin/env python3
"""Relay Gemini kecil untuk bot DuitKita.

Jalan di VPS wilayah yang didukung Gemini (Altare Dallas), bot di VPS
lain memanggilnya lewat reverse SSH tunnel ke 127.0.0.1. Kunci Gemini
hanya ada di .env relay ini; bot hanya memegang token relay.

Env: GEMINI_API_KEY, RELAY_TOKEN, RELAY_PORT (bawaan 18080).
Hanya stdlib Python 3, tanpa dependency.
"""
import hmac
import json
import os
import re
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

API_KEY = os.environ.get("GEMINI_API_KEY", "")
TOKEN = os.environ.get("RELAY_TOKEN", "")
PORT = int(os.environ.get("RELAY_PORT", "18080"))
MODEL_RE = re.compile(r"^[a-z0-9][a-z0-9.\-]{0,63}$")
MAX_BODY = 256 * 1024


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):  # jangan log isi permintaan
        pass

    def _send(self, status, payload):
        body = payload if isinstance(payload, bytes) else json.dumps(payload).encode()
        self.send_response(status)
        self.send_header("content-type", "application/json")
        self.send_header("content-length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _authorized(self):
        given = self.headers.get("authorization", "")
        return bool(TOKEN) and hmac.compare_digest(given, f"Bearer {TOKEN}")

    def do_GET(self):
        if self.path == "/health":
            return self._send(200, {"ok": True})
        return self._send(404, {"error": "tidak ditemukan"})

    def do_POST(self):
        if self.path != "/generate":
            return self._send(404, {"error": "tidak ditemukan"})
        if not self._authorized():
            return self._send(401, {"error": "token salah"})
        if not API_KEY:
            return self._send(500, {"error": "kunci Gemini belum terpasang"})
        length = int(self.headers.get("content-length") or 0)
        if length <= 0 or length > MAX_BODY:
            return self._send(413, {"error": "isi permintaan tidak wajar"})
        try:
            payload = json.loads(self.rfile.read(length))
            model = str(payload["model"])
            request_body = payload["request"]
            assert MODEL_RE.match(model) and isinstance(request_body, dict)
        except Exception:
            return self._send(400, {"error": "format permintaan salah"})
        url = ("https://generativelanguage.googleapis.com/v1beta/models/"
               f"{model}:generateContent")
        req = urllib.request.Request(
            url,
            data=json.dumps(request_body).encode(),
            headers={"content-type": "application/json",
                     "x-goog-api-key": API_KEY},
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=30) as res:
                return self._send(res.status, res.read())
        except urllib.error.HTTPError as e:
            return self._send(e.code, e.read())
        except Exception as e:
            return self._send(502, {"error": f"Gemini tidak terjangkau: {e}"})


if __name__ == "__main__":
    server = ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
    print(f"relay Gemini mendengarkan 127.0.0.1:{PORT}", flush=True)
    server.serve_forever()
