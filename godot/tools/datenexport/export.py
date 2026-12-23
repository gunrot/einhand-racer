"""Exportiert Autos und Strecken aus web3d/ nach godot/data/ (Browser rechnet, dieses Skript packt).

export.py          alles
export.py costa    nur diese Strecke (und die Autos)
export.py autos    nur Autos und Cockpit
"""
import glob, http.server, json, os, sys, threading, zstandard
from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
WEB, OUT = os.path.join(ROOT, "web3d"), os.path.join(ROOT, "godot", "data")


class H(http.server.SimpleHTTPRequestHandler):
    def __init__(s, *a):
        super().__init__(*a, directory=WEB)

    def log_message(s, *a):
        pass

    def send(s, b, kind):
        s.send_response(200); s.send_header("Content-Type", kind); s.send_header("Content-Length", str(len(b))); s.end_headers(); s.wfile.write(b)

    def do_GET(s):
        p = s.path.split("?")[0]
        if p == "/export.html":
            return s.send(open(os.path.join(HERE, "export.html"), "rb").read(), "text/html")
        if p == "/js/world.js":  # Sichtweiten der Objekte mit herausgeben
            t = open(os.path.join(WEB, "js", "world.js"), encoding="utf-8").read().replace("return { group: g, update", "return { group: g, objs, update")
            # jede Fensterscheibe bekommt eine Zufallszahl, damit nachts einzelne leuchten können
            t = t.replace("lit ? [1, 1, 1] : [1, 1, 1]", "lit ? [1, 1, 1] : [GR(), 1, 1]") + "\nconst GR = rng(4711);\n"
            return s.send(t.encode(), "text/javascript")
        super().do_GET()

    def do_POST(s):
        n = os.path.basename(s.path); b = s.rfile.read(int(s.headers["Content-Length"]))
        if n.endswith(".bin"):
            b = zstandard.ZstdCompressor(level=19).compress(b)
        with open(os.path.join(OUT, n), "wb") as f:
            f.write(b)
        s.send(b"", "text/plain")


only = sys.argv[1] if len(sys.argv) > 1 else ""
for f in glob.glob(os.path.join(OUT, (only or "*") + "_*.png")):
    os.remove(f)
srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H)
threading.Thread(target=srv.serve_forever, daemon=True).start()
with sync_playwright() as p:
    b = p.chromium.launch(args=["--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
    pg = b.new_page()
    pg.on("pageerror", lambda e: print("Fehler:", e))
    pg.goto(f"http://127.0.0.1:{srv.server_port}/export.html" + (f"?t={only}" if only else ""))
    pg.wait_for_function("document.title != 'x'", timeout=900000)
    for k, v in json.loads(pg.title()).items():
        print(k, v["mb"], "MB roh,", v["objs"], "Objekte")
    b.close()
