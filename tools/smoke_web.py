"""Load the actual web release over loopback and catch browser startup errors."""

import os
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from threading import Thread

from playwright.sync_api import sync_playwright


SITE = Path(__file__).resolve().parents[1] / "build" / "web"


def main():
    handler = partial(SimpleHTTPRequestHandler, directory=str(SITE))
    with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server, sync_playwright() as playwright:
        Thread(target=server.serve_forever, daemon=True).start()
        try:
            browser = playwright.chromium.launch(
                channel=os.environ.get("BROWSER_CHANNEL", "chrome"),
                args=["--enable-unsafe-swiftshader"],
            )
            page = browser.new_page(viewport={"width": 1280, "height": 720})
            errors = []
            page.on("pageerror", lambda error: errors.append(str(error)))
            page.on("console", lambda msg: errors.append(msg.text) if msg.type == "error" else None)
            page.on("response", lambda res: errors.append(f"{res.status} {res.url}") if res.status >= 400 else None)
            page.goto(f"http://127.0.0.1:{server.server_port}/")
            page.locator("#canvas").wait_for(state="visible")
            page.locator("#status").wait_for(state="detached", timeout=60000)
            page.wait_for_function("document.querySelector('#canvas').width > 0")
            page.keyboard.press("Space")
            page.wait_for_timeout(1000)
            if errors:
                raise SystemExit("\n".join(errors))
            browser.close()
            print("PASS: Web export started in Chromium.")
        finally:
            server.shutdown()


if __name__ == "__main__":
    main()
