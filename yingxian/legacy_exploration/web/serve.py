#!/usr/bin/env python3
"""Serve this Web export on localhost, with optional precompressed assets."""

import argparse
import errno
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import sys
from urllib.parse import unquote, urlsplit
import webbrowser


WEB_ROOT = Path(__file__).resolve().parent
COMPRESSIBLE = {".wasm", ".pck", ".js"}


def accepts_gzip(value):
    """Honor an explicit gzip q=0 even when a wildcard is present."""
    accepted = {}
    for item in value.split(","):
        parts = [part.strip() for part in item.split(";")]
        name = parts[0].lower()
        if not name:
            continue
        quality = 1.0
        for part in parts[1:]:
            if part.lower().startswith("q="):
                try:
                    quality = float(part[2:])
                except ValueError:
                    quality = 0.0
        accepted[name] = min(1.0, max(0.0, quality))
    return accepted.get("gzip", accepted.get("*", 0.0)) > 0.0


class ExportHandler(SimpleHTTPRequestHandler):
    extensions_map = {
        **SimpleHTTPRequestHandler.extensions_map,
        ".wasm": "application/wasm",
        ".pck": "application/octet-stream",
        ".js": "text/javascript; charset=utf-8",
    }

    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(WEB_ROOT), **kwargs)

    def send_head(self):
        # Resolve symlinks too, so a file inside this folder cannot expose a
        # linked file outside the exported game directory.
        try:
            request_path = unquote(urlsplit(self.path).path)
            if "\x00" in request_path or any(
                part.startswith(".") for part in request_path.split("/") if part
            ):
                self.send_error(403, "Path is outside the public export")
                return None
            original = Path(self.translate_path(self.path)).resolve()
            if original != WEB_ROOT and WEB_ROOT not in original.parents:
                self.send_error(403, "Path is outside the public export")
                return None
            if original.is_dir():
                original = (original / "index.html").resolve()
                if WEB_ROOT not in original.parents:
                    self.send_error(403, "Path is outside the public export")
                    return None
            if not original.is_file():
                self.send_error(404, "Export file not found")
                return None

            compressed = False
            target = original
            if original.suffix.lower() in COMPRESSIBLE and accepts_gzip(
                self.headers.get("Accept-Encoding", "")
            ):
                candidate = Path(str(original) + ".gz").resolve()
                if (
                    WEB_ROOT in candidate.parents
                    and candidate.is_file()
                    and candidate.stat().st_mtime >= original.stat().st_mtime
                ):
                    target = candidate
                    compressed = True
            stream = target.open("rb")
            size = target.stat().st_size
        except (OSError, ValueError):
            self.send_error(404, "Export file not found")
            return None

        self.send_response(200)
        self.send_header("Content-Type", self.guess_type(str(original)))
        self.send_header("Content-Length", str(size))
        self.send_header("Last-Modified", self.date_time_string(original.stat().st_mtime))
        self.send_header("Cache-Control", "no-cache")
        self.send_header("X-Content-Type-Options", "nosniff")
        if original.suffix.lower() in COMPRESSIBLE:
            self.send_header("Vary", "Accept-Encoding")
        if compressed:
            self.send_header("Content-Encoding", "gzip")
        self.end_headers()
        return stream


def create_server(port):
    try:
        return ThreadingHTTPServer(("127.0.0.1", port), ExportHandler)
    except OSError as error:
        if error.errno not in (errno.EADDRINUSE, 10048):
            raise
        print("端口 %d 已被占用，正在选择空闲端口。" % port, flush=True)
        return ThreadingHTTPServer(("127.0.0.1", 0), ExportHandler)


def main():
    parser = argparse.ArgumentParser(description="在本机浏览器中打开应县木塔探索场景。")
    parser.add_argument("--port", type=int, default=8877, help="首选端口，默认 8877；0 表示自动选择")
    parser.add_argument("--no-open", action="store_true", help="只启动服务，不自动打开浏览器")
    options = parser.parse_args()
    if not 0 <= options.port <= 65535:
        parser.error("--port 必须在 0 到 65535 之间")
    try:
        server = create_server(options.port)
    except OSError as error:
        print("无法启动本地服务：%s" % error, file=sys.stderr)
        return 1

    url = "http://127.0.0.1:%d/" % server.server_address[1]
    print("应县木塔 · 浏览器探索版", flush=True)
    print("浏览器地址：" + url, flush=True)
    print("保持此窗口开启。结束时按 Ctrl+C，或关闭此窗口。", flush=True)
    if not (WEB_ROOT / "index.html").is_file():
        print("提示：尚未找到 index.html，请确认完整解压了 Web 导出文件。", flush=True)
    if not options.no_open:
        try:
            if not webbrowser.open(url):
                print("请手动复制上方地址到浏览器。", flush=True)
        except webbrowser.Error:
            print("请手动复制上方地址到浏览器。", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\n本地服务已停止。", flush=True)
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
