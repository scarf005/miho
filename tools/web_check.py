"""Load the web build in headless Chromium and exit 1 when the page or the engine reports an
error, or when the Rust extension does not start within the time limit.

just web-check, or: uv run --with playwright tools/web_check.py build/web [seconds]
"""

import functools
import http.server
import sys
import threading

from playwright.sync_api import sync_playwright

# The engine prints this once the Rust side module has loaded and started.
STARTED = "Initialize godot-rust"
# How long the game runs after that start, to catch an error of the first scene.
AFTER_START_MS = 5000


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args) -> None:
        pass


def serve(root: str) -> http.server.ThreadingHTTPServer:
    handler = functools.partial(Quiet, directory=root)
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server


def main() -> int:
    root = sys.argv[1]
    limit_ms = int(sys.argv[2]) * 1000 if len(sys.argv) > 2 else 60000
    server = serve(root)
    errors: list[str] = []
    started = threading.Event()

    def on_console(msg) -> None:
        print(f"console.{msg.type}: {msg.text}")
        if STARTED in msg.text:
            started.set()
        if msg.type == "error" or msg.text.startswith(("ERROR:", "SCRIPT ERROR:")):
            errors.append(msg.text)

    with sync_playwright() as p:
        browser = p.chromium.launch(
            args=["--enable-unsafe-swiftshader", "--use-angle=swiftshader"]
        )
        page = browser.new_page()
        page.on("console", on_console)
        page.on("pageerror", lambda e: errors.append(f"page error: {e}"))
        page.on("requestfailed", lambda r: errors.append(f"request failed: {r.url}"))
        page.goto(f"http://127.0.0.1:{server.server_address[1]}/index.html")
        waited = 0
        while not started.is_set() and not errors and waited < limit_ms:
            page.wait_for_timeout(250)
            waited += 250
        if started.is_set() and not errors:
            page.wait_for_timeout(AFTER_START_MS)
        browser.close()
    server.shutdown()
    for e in errors:
        print(f"error: {e}", file=sys.stderr)
    if not started.is_set():
        print(f"error: no '{STARTED}' within {limit_ms // 1000} s", file=sys.stderr)
        return 1
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
