#!/usr/bin/env python3
"""Draw a model file without Studio.

    python3 tools/preview/shot.py assets/Map.rbxm views.json out_dir

views.json: [{"name": "gate", "from": [x,y,z], "to": [x,y,z], "night": false}]
Needs: lune, playwright, and three.module.js next to viewer.html
(npm pack three, then copy build/three.module.js and build/three.core.js).
"""
import base64, functools, http.server, json, pathlib, subprocess, sys, threading
from playwright.sync_api import sync_playwright

here = pathlib.Path(__file__).parent
model, views, out = sys.argv[1], json.load(open(sys.argv[2])), pathlib.Path(sys.argv[3])
out.mkdir(parents=True, exist_ok=True)
data = out / "scene.json"
subprocess.run(["lune", "run", str(here / "export"), model, str(data)], check=True)


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=str(here)))
threading.Thread(target=server.serve_forever, daemon=True).start()
with sync_playwright() as p:
    browser = p.chromium.launch(channel="chrome", args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
    page = browser.new_page(viewport={"width": 1280, "height": 720})
    page.on("pageerror", lambda e: print("page error:", e))
    page.goto(f"http://127.0.0.1:{server.server_port}/viewer.html")
    page.wait_for_function("window.ready === true")
    page.evaluate("d => window.build(d)", json.loads(data.read_text()))
    for view in views:
        view.setdefault("w", 1280)
        view.setdefault("h", 720)
        url = page.evaluate("v => window.shoot(v)", view)
        (out / f"{view['name']}.{'png' if view.get('cut') else 'jpg'}").write_bytes(base64.b64decode(url.split(",")[1]))
        print("wrote", view["name"])
    browser.close()
