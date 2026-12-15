#!/usr/bin/env python3
"""Deterministic, loopback-only HTTP fixture for the iOS M2 XCTest branches."""

from argparse import ArgumentParser
from collections import Counter
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import re
import socket
import ssl
from threading import Event, Lock
from urllib.parse import parse_qs, urlsplit

import m3


MEDIA = bytes(range(256)) * (3 * 4096)
PNG_1X1 = bytes.fromhex(
    "89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c489"
    "0000000a49444154789c63000100000500010d0a2db40000000049454e44ae426082"
)
TITLE = "受控回环书"
AUTHOR = "测试作者"
CHAPTERS = ("第一章", "第二章", "第三章", "第四章")
CONTENTS = (
    "墨纸青松，受控回环正文。中文𠀀与Café都在这一段，供阅读位置及换源核验。"
    "这一段是固定输入，用来核验多层书源检测、真实正文处理、本地缓存读回及不同版本之间的阅读位置。",
    "第二章回环正文，章节下载完成后应当可从 Core 本地缓存逐字读取。",
    "第三章回环正文，仅在启用网络时由受控服务器返回。",
    "第四章回环正文，用于核验独立进程恢复原下载操作。",
    "第五章回环正文，用于核验保留旧目录坐标的尾部更新。",
)


class Fixture:
    def __init__(self):
        self.lock = Lock()
        self.counters = Counter()
        self.modes = {}
        self.gates = {}
        self.failures = []

    def arrive(self, path, default="ok"):
        with self.lock:
            self.counters[path] += 1
            mode = self.modes.get(path, default)
            if mode == "failOnce":
                self.modes[path] = "ok"
                mode = "offline"
            if mode == "hold":
                gate = self.gates.setdefault(path, Event())
            else:
                gate = None
            return mode, gate

    def configure(self, path, mode):
        with self.lock:
            if old := self.gates.pop(path, None):
                old.set()
            self.modes[path] = mode
            if mode == "hold":
                self.gates[path] = Event()

    def release(self, path):
        with self.lock:
            self.modes[path] = "ok"
            if gate := self.gates.pop(path, None):
                gate.set()

    def record_failure(self, message):
        with self.lock:
            self.failures.append(message)

    def state(self):
        with self.lock:
            return {
                "counters": dict(self.counters),
                "holds": sorted(self.gates),
                "failures": list(self.failures),
            }


def source_rules(base, name="M2 回环来源", group="M2", login=True):
    rules = {
        "bookSourceUrl": base,
        "bookSourceName": name,
        "bookSourceGroup": group,
        "bookSourceType": 0,
        "enabled": True,
        "searchUrl": base + "/search?q={{key}}",
        "ruleSearch": {
            "bookList": "ul.results li.book",
            "name": "span.name@text",
            "author": "span.author@text",
            "bookUrl": "a.detail@href",
        },
        "ruleBookInfo": {"name": "h1@text", "author": "p.author@text", "tocUrl": "a.toc@href"},
        "ruleToc": {"chapterList": "ol.toc li", "chapterName": "a@text", "chapterUrl": "a@href"},
        "ruleContent": {"content": "div.content@text"},
    }
    if login:
        rules["loginUrl"] = base + "/login"
    return rules


class Handler(BaseHTTPRequestHandler):
    server_version = "ReaderM2Fixture/1"

    def log_message(self, _, *_args):
        pass

    def do_GET(self):
        self.route()

    def do_POST(self):
        self.route()

    def reply(self, status, body, content_type="text/plain; charset=utf-8", **headers):
        raw = body.encode() if isinstance(body, str) else body
        self.send_response(status)
        if content_type is not None:
            self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(raw)))
        for key, value in headers.items():
            self.send_header(key.replace("_", "-"), str(value))
        self.end_headers()
        try:
            self.wfile.write(raw)
        except (BrokenPipeError, ConnectionResetError):
            # An explicit transport cancellation closes the held client socket.
            pass

    def json(self, payload):
        self.reply(200, json.dumps(payload, ensure_ascii=False), "application/json")

    def html(self, body):
        self.reply(200, "<!doctype html><meta charset=utf-8>" + body, "text/html; charset=utf-8")

    def route(self):
        url = urlsplit(self.path)
        path = url.path
        query = parse_qs(url.query, keep_blank_values=True)
        fixture = self.server.fixture
        if path.startswith("/control/"):
            self.control(path, query)
            return
        held = ("/host/hold", "/host/media-hold", "/host/document-hold", "/host/web-hold")
        default = "hold" if path in held else "ok"
        mode, gate = fixture.arrive(path, default)
        print(f"HTTP {self.command} {path} mode={mode}", flush=True)
        if gate is not None and not gate.wait(timeout=90):
            message = f"unreleased fixture gate: {path}"
            fixture.record_failure(message)
            self.reply(504, message)
            return
        if mode == "offline":
            self.reply(503, "intentional fixture outage")
            return
        if mode == "disconnect":
            self.close_connection = True
            self.connection.shutdown(socket.SHUT_RDWR)
            return
        if mode == "package2" and path.endswith("/package/1"):
            path = path[:-1] + "2"
        if path.startswith("/host/"):
            self.host(path, query)
            return
        if m3.route(self, path, query) or self.books(path, mode, query):
            return
        self.reply(404, "unknown fixture route")

    def control(self, path, query):
        fixture = self.server.fixture
        if path == "/control/state" and self.command == "GET":
            self.json(fixture.state())
            return
        target = query.get("path", [None])[0]
        if self.command != "POST" or not target or not target.startswith(("/host/", "/books/", "/m3/")):
            self.reply(400, "invalid fixture control")
            return
        if path == "/control/release":
            fixture.release(target)
        elif path == "/control/configure":
            mode = query.get("mode", [None])[0]
            if mode not in ("ok", "hold", "offline", "disconnect", "failOnce", "package2", "toc2", "tocRewrite"):
                self.reply(400, "invalid fixture mode")
                return
            fixture.configure(target, mode)
        else:
            self.reply(404, "unknown fixture control")
            return
        self.json(fixture.state())

    def host(self, path, query):
        if path == "/host/echo":
            size = int(self.headers.get("Content-Length", "0"))
            encoded = self.rfile.read(min(size, 64))
            cookie = self.headers.get("Cookie", "")
            if self.command != "POST" or size != 4 or encoded != bytes.fromhex("d6d0cec4"):
                self.server.fixture.record_failure("POST GBK wire bytes disagreed")
                self.reply(422, "incorrect Core GBK bytes")
                return
            print(f"HTTP GBK {encoded.hex()} cookiePresent={bool(cookie)}", flush=True)
            self.reply(200, "ACK " + encoded.decode("gbk"), X_Reader_Request_Cookie=cookie)
        elif path == "/host/unavailable":
            self.reply(503, "intentional fixture outage")
        elif path == "/host/unavailable-over-budget":
            self.stream_over_budget(503, "text/plain; charset=utf-8")
        elif path == "/host/status-404":
            self.reply(404, "missing page body")
        elif path == "/host/empty":
            self.reply(204, b"")
        elif path == "/host/gbk-meta":
            self.reply(200, b"<!doctype html><meta charset=gbk><p>" + "中文".encode("gbk") + b"</p>", "text/html")
        elif path == "/host/gbk-header":
            self.reply(200, b"<p>" + "中文".encode("gbk") + b"</p>", 'text/html; charset="GBK"')
        elif path == "/host/binary-png":
            self.reply(200, PNG_1X1, "image/png")
        elif path == "/host/binary-empty-200":
            self.reply(200, b"", "image/png")
        elif path == "/host/binary-empty-204":
            self.reply(204, b"", "image/png")
        elif match := re.fullmatch(r"/host/status-error-raw/(401|403|503)/(binary|nonutf8)", path):
            status = int(match[1])
            variant = match[2]
            if variant == "binary":
                self.reply(status, PNG_1X1, "application/octet-stream")
            else:
                self.reply(status, b"<!doctype html><p>" + bytes([0xFF, 0xFE, 0x80, 0x81]) + b"</p>", "text/html")
        elif match := re.fullmatch(r"/host/status-binary-raw/(200|302)", path):
            self.reply(int(match[1]), PNG_1X1, "application/octet-stream")
        elif path == "/host/import-doc":
            self.import_doc(query)
        elif path == "/host/inspect-body":
            size = int(self.headers.get("Content-Length", "0"))
            raw = self.rfile.read(min(size, 256 * 1024))
            self.json({
                "method": self.command,
                "contentType": self.headers.get("Content-Type", ""),
                "contentLength": size,
                "bodyHex": raw.hex(),
            })
        elif path == "/host/hold":
            self.reply(200, "released")
        elif path in ("/host/document", "/host/document-hold", "/host/web-hold"):
            self.html("<title>M2 loopback document</title><p>Real WebKit loopback fixture.</p>")
        elif path == "/host/redirect":
            self.reply(302, "", Location="/host/document")
        elif path == "/host/redirect-cross-origin":
            self.reply(302, "", Location=f"http://localhost:{self.server.server_port}/host/redirect-inspect")
        elif path == "/host/redirect-inspect":
            forwarded = sum(name in self.headers for name in ("Authorization", "Cookie", "Proxy-Authorization"))
            self.reply(200, str(forwarded))
        elif path == "/host/body-over-budget":
            self.stream_over_budget(200, "application/octet-stream")
        elif path == "/host/cookie":
            headers = {}
            if value := query.get("set", [""])[0]:
                if not re.fullmatch(r"[A-Za-z0-9_=-]{1,100}", value):
                    self.reply(400, "invalid fixture cookie")
                    return
                headers["Set_Cookie"] = value + "; Path=/; Max-Age=3600"
            self.reply(200, self.headers.get("Cookie", ""), **headers)
        elif path in ("/host/media", "/host/media-hold"):
            match = re.fullmatch(r"bytes=(\d+)-(\d*)", self.headers.get("Range", ""))
            if match:
                start = int(match[1])
                end = min(int(match[2]), len(MEDIA) - 1) if match[2] else len(MEDIA) - 1
                if start > end:
                    self.reply(416, "", Content_Range=f"bytes */{len(MEDIA)}")
                else:
                    print(f"HTTP MEDIA bytes={start}-{end}/{len(MEDIA)}", flush=True)
                    self.reply(206, MEDIA[start:end + 1], "application/octet-stream",
                               Content_Range=f"bytes {start}-{end}/{len(MEDIA)}", Accept_Ranges="bytes")
            elif self.headers.get("Range"):
                self.reply(416, "", Content_Range=f"bytes */{len(MEDIA)}")
            else:
                self.reply(200, MEDIA, "application/octet-stream", Accept_Ranges="bytes")
        else:
            self.reply(404, "unknown Host fixture route")

    def import_doc(self, query):
        status = int(query.get("status", ["200"])[0])
        ct_key = query.get("ct", ["json"])[0]
        kind = query.get("kind", ["valid"])[0]
        content_types = {
            "json": "application/json",
            "octet": "application/octet-stream",
            "png": "image/png",
            "text": "text/plain; charset=utf-8",
            "none": None,
        }
        if ct_key not in content_types:
            self.reply(400, "unknown import-doc ct")
            return
        origin = f"http://127.0.0.1:{self.server.server_port}"
        if kind == "valid":
            payload = json.dumps(
                [source_rules(origin + f"/books/importdoc/{item}", name=f"导入来源 {item}") for item in ("primary", "other")],
                ensure_ascii=False,
            ).encode("utf-8")
        elif kind == "valid-bom":
            payload = b"\xef\xbb\xbf" + json.dumps(
                [source_rules(origin + "/books/importdocbom/primary", name="导入来源 BOM")],
                ensure_ascii=False,
            ).encode("utf-8")
        elif kind == "sub":
            payload = json.dumps(
                [source_rules(origin + "/books/subdoc/primary/package/1", name="回环订阅 v1", group="v1", login=False)],
                ensure_ascii=False,
            ).encode("utf-8")
        elif kind == "empty":
            payload = b""
        elif kind == "bom-only":
            payload = b"\xef\xbb\xbf"
        elif kind == "invalid-binary":
            payload = PNG_1X1
        else:
            self.reply(400, "unknown import-doc kind")
            return
        self.reply(status, payload, content_types[ct_key])

    def stream_over_budget(self, status, content_type):
        # Omit Content-Length to exercise the running budget over many
        # delegate data callbacks, independent of the early header check.
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.end_headers()
        block = b"x" * (64 * 1024)
        try:
            for _ in range(129):
                self.wfile.write(block)
        except (BrokenPipeError, ConnectionResetError):
            pass

    def books(self, path, mode, query):
        match = re.fullmatch(r"/books/([a-z0-9]+)/([a-z]+)/(search|detail|toc|chapter/[1-5]|login|rules|import|package/[12])", path)
        if not match:
            return False
        suite, edition, route = match.groups()
        root = f"/books/{suite}/{edition}"
        if route == "search":
            if suite.startswith("uiflow") and (query.get("q") not in ([suite], [TITLE]) or edition not in ("primary", "other")):
                self.html('<ul class="results"></ul>')
                return True
            self.html(f'<ul class="results"><li class="book"><span class="name">{TITLE}</span>'
                      f'<span class="author">{AUTHOR}</span><a class="detail" href="{root}/detail">详情</a></li></ul>')
        elif route == "detail":
            self.html(f'<h1>{TITLE}</h1><p class="author">{AUTHOR}</p><a class="toc" href="{root}/toc">目录</a>')
        elif route == "toc":
            titles = CHAPTERS
            if mode == "toc2":
                titles = (*CHAPTERS, "第五章")
            elif mode == "tocRewrite":
                titles = ("改写后的开篇章节", *CHAPTERS[1:])
            entries = "".join(f'<li><a href="{root}/chapter/{index}">{title}</a></li>'
                              for index, title in enumerate(titles, start=1))
            self.html(f'<ol class="toc">{entries}</ol>')
        elif route.startswith("chapter/"):
            text = CONTENTS[int(route[-1]) - 1]
            self.html(f'<div class="content">{text}</div>')
        elif route == "login":
            self.html("<title>M2 Source Login</title><h1>受控书源登录</h1>"
                      "<p>此页面用于核验真实浏览器导航。</p>"
                      f'<a href="{root}/detail">查看书目与登录说明</a>')
        elif route == "rules":
            base = f"http://127.0.0.1:{self.server.server_port}{root}"
            self.json(source_rules(base, name=f"回环来源 {edition}"))
        elif route == "import" and edition == "primary":
            origin = f"http://127.0.0.1:{self.server.server_port}"
            suffix = f" {suite}" if suite.startswith("uiflow") else ""
            self.json([source_rules(origin + f"/books/{suite}/{item}", name=f"回环来源 {item}{suffix}")
                       for item in ("primary", "other")])
        elif route.startswith("package/"):
            origin = f"http://127.0.0.1:{self.server.server_port}"
            version = route[-1]
            package = [source_rules(origin + root, name=f"回环订阅 v{version}", group=f"v{version}", login=False)]
            if version == "2":
                package.append(source_rules(origin + f"/books/{suite}/addition", name="新增来源", login=False))
            self.json(package)
        return True


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=18765)
    parser.add_argument("--tls-cert")
    parser.add_argument("--tls-key")
    args = parser.parse_args()
    if bool(args.tls_cert) != bool(args.tls_key):
        parser.error("TLS requires both fixture certificate and private key")
    with ThreadingHTTPServer(("127.0.0.1", args.port), Handler) as server:
        server.fixture = Fixture()
        scheme = "http"
        if args.tls_cert:
            context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
            context.minimum_version = ssl.TLSVersion.TLSv1_2
            context.load_cert_chain(args.tls_cert, args.tls_key)
            server.socket = context.wrap_socket(server.socket, server_side=True)
            scheme = "https"
        print(f"M2_FIXTURE_READY {scheme}://127.0.0.1:{server.server_port}", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
