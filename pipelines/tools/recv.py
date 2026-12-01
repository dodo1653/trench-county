# Tiny POST receiver: Studio posts data, it is saved under recv/<name> (name from the URL path, basename only).
import http.server, os, sys
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "recv")
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        n = int(self.headers.get("Content-Length", 0))
        body = self.rfile.read(n)
        name = os.path.basename(self.path.strip("/")) or "data.bin"
        with open(os.path.join(OUT, name), "wb") as f:
            f.write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok")
    def log_message(self, *a): pass
http.server.HTTPServer(("127.0.0.1", 8766), H).serve_forever()
