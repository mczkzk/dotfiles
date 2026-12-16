#!/usr/bin/env python3
"""Lets a draft page put files on the clipboard with one click.

A web page cannot copy files itself, so the page asks this small server, which
only listens on this computer, and the server runs copy-files.sh. A request
needs the secret that md-to-html.sh writes into the pages it builds, so other
web sites cannot use it. The server stops by itself after a few idle hours.

Usage: copy-server.py   (started by md-to-html.sh when a draft has attachments)
"""
import json
import pathlib
import secrets
import subprocess
import sys
import time
from http.server import BaseHTTPRequestHandler, HTTPServer

PORT = 47615
IDLE_SECONDS = 8 * 3600
TOKEN = (pathlib.Path.home() / ".cache/md-to-html/token").read_text().strip()
HELPER = pathlib.Path(__file__).resolve().with_name("copy-files.sh")
last_used = time.time()


class Handler(BaseHTTPRequestHandler):
    def reply(self, status, text):
        body = text.encode()
        self.send_response(status)
        # The page is a local file, which browsers treat as a foreign origin
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        self.reply(200, "ok")

    def do_POST(self):
        global last_used
        last_used = time.time()
        try:
            request = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
            token, files = str(request["token"]), [str(f) for f in request["files"]]
        except (ValueError, KeyError, TypeError):
            return self.reply(400, "bad request")
        if not secrets.compare_digest(token, TOKEN):
            return self.reply(403, "wrong token")
        if not files or not all(pathlib.Path(f).is_absolute() and pathlib.Path(f).is_file() for f in files):
            return self.reply(404, "a file is missing")
        done = subprocess.run([str(HELPER), *files], capture_output=True, text=True)
        self.reply(200 if done.returncode == 0 else 500, done.stdout or done.stderr)

    def log_message(self, *args):
        pass


try:
    server = HTTPServer(("127.0.0.1", PORT), Handler)
except OSError:
    sys.exit(0)  # another copy is already serving
server.timeout = 60
while time.time() - last_used < IDLE_SECONDS:
    server.handle_request()
