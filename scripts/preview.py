"""Serve the built site locally at the GitHub Pages project path."""

from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import sys
from urllib.parse import urlsplit


class Preview(BaseHTTPRequestHandler):
    def do_GET(self):
        path = urlsplit(self.path).path
        if path in ("/", "/steam-nix"):
            self.send_response(302)
            self.send_header("Location", "/steam-nix/")
            self.end_headers()
            return
        page = {
            "/steam-nix/": "index.html",
            "/steam-nix/index.html": "index.html",
            "/steam-nix/sitemap.xml": "sitemap.xml",
        }.get(path, "404.html")
        content = (Path("result-docs") / page).read_bytes()
        self.send_response(404 if page == "404.html" else 200)
        mime = "application/xml" if page.endswith(".xml") else "text/html"
        self.send_header("Content-Type", f"{mime}; charset=utf-8")
        self.send_header("Content-Length", str(len(content)))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(content)

    do_HEAD = do_GET


with ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), Preview) as server:
    print(f"http://127.0.0.1:{server.server_port}/steam-nix/", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
