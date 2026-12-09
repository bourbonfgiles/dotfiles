import http.server, json, time, sys
start = time.time() - float(sys.argv[1]); end = time.time() + float(sys.argv[2])
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        body = json.dumps({"isReplay": False, "displayTime": round(time.time() - start, 1), "players": [
            {"id": 1, "name": "Me", "type": "user", "race": "Zerg", "result": "Undecided" if time.time() < end else "Victory"},
            {"id": 2, "name": "Them", "type": "user", "race": "Prot", "result": "Undecided" if time.time() < end else "Victory"}]}).encode()
        self.send_response(200); self.send_header("Content-Type", "application/json"); self.end_headers(); self.wfile.write(body)
    def log_message(self, *a): pass
http.server.HTTPServer(("127.0.0.1", 6120), H).serve_forever()
