#!/usr/bin/env python3
"""Draw the screens of the real client without Studio.

    lune run tests/client <dir> ro 1280 720
    python3 tools/preview/ui.py <dir> [background.jpg]

Also lists texts that do not fit their box. Needs three.module.js and
fonts.css next to ui.html.
"""
import functools, http.server, json, pathlib, shutil, sys, threading
from playwright.sync_api import sync_playwright

here = pathlib.Path(__file__).parent
folder = pathlib.Path(sys.argv[1])
background = None
if len(sys.argv) > 2:
    shutil.copy(sys.argv[2], here / "background.jpg")
    background = "background.jpg"


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=str(here)))
threading.Thread(target=server.serve_forever, daemon=True).start()
with sync_playwright() as p:
    browser = p.chromium.launch(channel="chrome", args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
    page = browser.new_page()
    page.on("pageerror", lambda e: print("page error:", e))
    page.goto(f"http://127.0.0.1:{server.server_port}/ui.html")
    page.wait_for_function("window.ready === true")
    for path in sorted(folder.glob("*.json")):
        data = json.loads(path.read_text())
        page.set_viewport_size({"width": data["width"], "height": data["height"]})
        problems = page.evaluate("([d, b]) => window.render(d, b)", [data, background])
        page.screenshot(path=str(path.with_suffix(".jpg")), type="jpeg", quality=90)
        print(path.stem, *("\n    does not fit: " + t for t in problems))
    browser.close()
