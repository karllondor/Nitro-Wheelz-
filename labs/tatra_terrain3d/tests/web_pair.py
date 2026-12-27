"""Run both shipped Web templates in separate local origins and Chromium contexts."""
import argparse
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
from threading import Thread
import time

from playwright.sync_api import sync_playwright


class Handler(SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        super().end_headers()

    def log_message(self, *args):
        pass


def run(browser, directory, mode):
    console, errors, failed = [], [], []
    handler = partial(Handler, directory=str(directory))
    with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
        Thread(target=server.serve_forever, daemon=True).start()
        context = browser.new_context(viewport={"width": 640, "height": 360})
        page = context.new_page()
        page.on("pageerror", lambda e: errors.append(str(e)))
        page.on("console", lambda m: console.append(m.text))
        page.on("requestfailed", lambda r: failed.append(r.url))
        # Set Godot's documented start arguments only in the served HTML.
        # Engine, PCK and side modules are the unmodified release exports.
        html = (directory / "index.html").read_text(encoding="utf-8")
        args = json.dumps(["--", mode, "--benchmark"])
        if html.count('"args":[]') != 1:
            raise ValueError("unexpected Godot HTML template")
        page.route("**/index.html", lambda r: r.fulfill(content_type="text/html",
                   body=html.replace('"args":[]', '"args":' + args)))
        try:
            page.goto(f"http://127.0.0.1:{server.server_port}/index.html")
            deadline = time.monotonic() + 600
            result = None
            while time.monotonic() < deadline and not errors:
                page.wait_for_timeout(250)
                result = next((s for s in console if s.startswith("TATRA_RESULT ")), None)
                if result:
                    break
            page.wait_for_timeout(1500)  # include return-to-selector errors
            return {"browser": browser.version, "console": console, "page_errors": errors,
                    "failed_requests": failed,
                    "metrics": json.loads(result.removeprefix("TATRA_RESULT ")) if result else None}
        finally:
            context.close()
            server.shutdown()


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("original_web", type=Path)
    p.add_argument("native_web", type=Path)
    p.add_argument("output", type=Path)
    p.add_argument("--chromium", help="installed Chromium executable")
    args = p.parse_args()
    flags = ["--disable-dev-shm-usage", "--use-gl=angle", "--use-angle=swiftshader",
             "--enable-unsafe-swiftshader", "--autoplay-policy=no-user-gesture-required"]
    with sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=args.chromium, headless=True, args=flags)
        results = {"driver_args": flags, "original": run(browser, args.original_web, "--original"),
                   "native": run(browser, args.native_web, "--terrain3d")}
        browser.close()
    args.output.write_text(json.dumps(results, indent=2) + "\n", encoding="utf-8")
    for lane in ("original", "native"):
        d = results[lane]
        if d["page_errors"] or d["failed_requests"] or not d["metrics"] or d["metrics"]["failures"]:
            raise SystemExit(f"{lane} failed; see {args.output}")
        if d["metrics"]["variant"] != lane:
            raise SystemExit(f"{lane} loaded the wrong terrain")
    for key in ("fixture_sha256", "poses_sha256", "camera_transform", "car", "time", "camera",
                "quality", "viewport", "scale", "msaa", "method", "gpu", "warmup", "samples"):
        if results["original"]["metrics"][key] != results["native"]["metrics"][key]:
            raise SystemExit(f"A/B mismatch: {key}")


if __name__ == "__main__":
    main()
