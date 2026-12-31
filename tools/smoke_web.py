"""Load the actual web release over loopback and catch browser startup errors."""

import os
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from threading import Thread

import brotli
from playwright.sync_api import sync_playwright


SITE = Path(__file__).resolve().parents[1] / "build" / "web"
ENGINE = SITE / "index.wasm"
COMPRESSED = SITE / "index.wasm.br"


class WebHandler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(SITE), **kwargs)

    def send_head(self):
        encodings = {item.strip() for item in self.headers.get("Accept-Encoding", "").split(",")}
        if self.path != "/index.wasm" or "br" not in encodings:
            return super().send_head()
        self.send_response(200)
        self.send_header("Content-Type", "application/wasm")
        self.send_header("Content-Length", str(COMPRESSED.stat().st_size))
        self.send_header("Content-Encoding", "br")
        self.end_headers()
        return COMPRESSED.open("rb")


def main():
    if brotli.decompress(COMPRESSED.read_bytes()) != ENGINE.read_bytes():
        raise SystemExit("Brotli engine differs from the raw WebAssembly export")
    with ThreadingHTTPServer(("127.0.0.1", 0), WebHandler) as server, sync_playwright() as playwright:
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
            with page.expect_response("**/index.wasm") as engine:
                page.goto(f"http://127.0.0.1:{server.server_port}/")
            if engine.value.headers.get("content-encoding") != "br":
                raise SystemExit("Browser did not load the Brotli engine")
            page.locator("#canvas").wait_for(state="visible")
            page.locator("#status").wait_for(state="detached", timeout=60000)
            page.wait_for_function("document.querySelector('#canvas').width > 0")
            page.keyboard.press("Space")
            page.wait_for_timeout(1000)
            if errors:
                raise SystemExit("\n".join(errors))
            browser.close()
            print("PASS: Web export started in Chromium with the Brotli engine.")
        finally:
            server.shutdown()


if __name__ == "__main__":
    main()
