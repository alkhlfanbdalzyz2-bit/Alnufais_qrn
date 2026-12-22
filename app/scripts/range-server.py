# سيرفر اختبار يدعم Range، لأن مشغّل أبل ما يشغّل الصوت من سيرفر بدونه
import http.server, os, re, sys

class H(http.server.SimpleHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def do_GET(self):
        path = self.translate_path(self.path)
        if not os.path.isfile(path):
            return self.send_error(404)
        size = os.path.getsize(path)
        m = re.match(r'bytes=(\d+)-(\d*)$', self.headers.get('Range', ''))
        a, b = (int(m[1]), min(int(m[2] or size - 1), size - 1)) if m else (0, size - 1)
        if a > b:
            return self.send_error(416)
        self.send_response(206 if m else 200)
        self.send_header('Content-Type', 'audio/mp4')
        self.send_header('Accept-Ranges', 'bytes')
        self.send_header('Content-Length', str(b - a + 1))
        if m:
            self.send_header('Content-Range', f'bytes {a}-{b}/{size}')
        self.end_headers()
        with open(path, 'rb') as f:
            f.seek(a)
            self.wfile.write(f.read(b - a + 1))

http.server.ThreadingHTTPServer(('127.0.0.1', int(sys.argv[1])), H).serve_forever()
