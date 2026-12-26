"""Return a live snapshot of the internal service ports, without the Docker socket."""
from concurrent.futures import ThreadPoolExecutor
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from socket import create_connection
import json

PORTS = {"nginx": 443, "wordpress": 9000, "mariadb": 3306, "redis": 6379,
         "ftp": 2121, "static": 80, "adminer": 8080}


def reachable(name):
    try:
        with create_connection((name, PORTS[name]), timeout=2):
            return True
    except OSError:
        return False


class Status(BaseHTTPRequestHandler):
    def do_GET(self):
        with ThreadPoolExecutor(max_workers=len(PORTS)) as pool:
            state = dict(zip(PORTS, pool.map(reachable, PORTS)))
        body = json.dumps(state, indent=2).encode()
        self.send_response(200 if all(state.values()) else 503)
        self.send_header("Content-Type", "application/json")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


ThreadingHTTPServer(("0.0.0.0", 8080), Status).serve_forever()
