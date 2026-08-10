#!/usr/bin/env python3
"""Small Python 3.2-compatible HTTP fixture server with byte ranges.

BB10's mm-renderer seeks MP4 inputs with HTTP Range requests.  The Python
3.2 SimpleHTTPServer bundled on the device returns the complete object instead
of a 206 response, which makes mm-renderer stop with a read error.  This server
keeps the standard library directory handling while adding single-range GET
and HEAD support for deterministic, loopback-only media tests.
"""

from __future__ import print_function

import os
import re
import sys

try:
    from http.server import SimpleHTTPRequestHandler
    from socketserver import TCPServer, ThreadingMixIn
except ImportError:  # pragma: no cover - retained for old host interpreters.
    from SimpleHTTPServer import SimpleHTTPRequestHandler
    from SocketServer import TCPServer, ThreadingMixIn


_RANGE_RE = re.compile(r"^bytes=(\d*)-(\d*)$")


class RangeRequestHandler(SimpleHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "BB10RangeHTTP/1.0"

    def _reject_range(self, size):
        self.send_response(416, "Requested Range Not Satisfiable")
        self.send_header("Accept-Ranges", "bytes")
        self.send_header("Content-Range", "bytes */%d" % size)
        self.send_header("Content-Length", "0")
        self.end_headers()
        return None

    def send_head(self):
        self._response_range = None
        path = self.translate_path(self.path)
        if os.path.isdir(path):
            return SimpleHTTPRequestHandler.send_head(self)

        content_type = self.guess_type(path)
        try:
            source = open(path, "rb")
        except IOError:
            self.send_error(404, "File not found")
            return None

        stat = os.fstat(source.fileno())
        size = stat.st_size
        range_header = self.headers.get("Range")
        if range_header:
            match = _RANGE_RE.match(range_header.strip())
            if not match:
                source.close()
                return self._reject_range(size)

            first, last = match.groups()
            if not first and not last:
                source.close()
                return self._reject_range(size)

            if first:
                start = int(first)
                end = int(last) if last else size - 1
            else:
                suffix_length = int(last)
                if suffix_length <= 0:
                    source.close()
                    return self._reject_range(size)
                start = max(0, size - suffix_length)
                end = size - 1

            if start >= size or start > end:
                source.close()
                return self._reject_range(size)
            end = min(end, size - 1)

            self._response_range = (start, end)
            source.seek(start)
            self.send_response(206, "Partial Content")
            self.send_header("Content-Type", content_type)
            self.send_header("Accept-Ranges", "bytes")
            self.send_header(
                "Content-Range", "bytes %d-%d/%d" % (start, end, size))
            self.send_header("Content-Length", str(end - start + 1))
            self.send_header("Last-Modified", self.date_time_string(stat.st_mtime))
            self.end_headers()
            return source

        self.send_response(200)
        self.send_header("Content-Type", content_type)
        self.send_header("Accept-Ranges", "bytes")
        self.send_header("Content-Length", str(size))
        self.send_header("Last-Modified", self.date_time_string(stat.st_mtime))
        self.end_headers()
        return source

    def copyfile(self, source, outputfile):
        if self._response_range is None:
            return SimpleHTTPRequestHandler.copyfile(self, source, outputfile)

        start, end = self._response_range
        remaining = end - start + 1
        while remaining:
            chunk = source.read(min(64 * 1024, remaining))
            if not chunk:
                break
            outputfile.write(chunk)
            remaining -= len(chunk)


class ThreadingHTTPServer(ThreadingMixIn, TCPServer):
    allow_reuse_address = True
    daemon_threads = True


def main(argv):
    if len(argv) != 3:
        sys.stderr.write("usage: range_http_server.py ROOT PORT\n")
        return 2

    root = os.path.abspath(argv[1])
    port = int(argv[2])
    if not os.path.isdir(root):
        sys.stderr.write("fixture root is not a directory: %s\n" % root)
        return 2

    os.chdir(root)
    server = ThreadingHTTPServer(("127.0.0.1", port), RangeRequestHandler)
    print("BB10_RANGE_HTTP_READY root=%s port=%d" % (root, port))
    sys.stdout.flush()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
