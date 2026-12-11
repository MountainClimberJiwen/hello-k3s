import json
import os
import signal
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = int(os.environ.get("PORT", "8080"))
VERSION = "0.3.0"


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/healthz":
            self.reply({"status": "ok", "version": VERSION})
        elif self.path == "/":
            # GREETING is a non-secret variable set with `ship env set`.
            greeting = os.environ.get("GREETING", "Hello, World!")
            print(f"GET / -> {greeting}", flush=True)
            self.reply({"message": greeting, "version": VERSION})
        else:
            self.send_error(404)

    def reply(self, payload):
        body = json.dumps(payload).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, format, *args):
        pass  # keep kubelet probe requests out of the logs


def main():
    # As PID 1 in a container, SIGTERM is ignored unless handled explicitly.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    server = ThreadingHTTPServer(("", PORT), Handler)
    print(f"Hello, World! Listening on :{PORT}", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
