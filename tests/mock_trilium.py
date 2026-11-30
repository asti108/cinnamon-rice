#!/usr/bin/env python3
"""Minimal Trilium ETAPI mock for testing the notes widget offline.

python3 tests/mock_trilium.py PORT TOKEN [STATEFILE]
Implements the endpoints the widget uses, plus /admin/* helpers for tests:
  GET  /admin/dump               all notes as JSON
  POST /admin/edit/<id>          replace content (simulates an edit in Trilium's editor)
"""
import hashlib
import json
import os
import random
import string
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 37840
TOKEN = sys.argv[2] if len(sys.argv) > 2 else "test-token"
NOTES = {"root": {"noteId": "root", "title": "root", "type": "text", "mime": "text/html", "content": "",
                  "attributes": [], "parents": [], "children": [], "deleted": False, "isProtected": False,
                  "utc": "2026-01-01 00:00:00.000Z"}}
LOG = []


def nid():
    return "".join(random.choice(string.ascii_letters + string.digits) for _ in range(12))


def now():
    return time.strftime("%Y-%m-%d %H:%M:%S.000Z", time.gmtime())


def pojo(n):
    return {"noteId": n["noteId"], "title": n["title"], "type": n["type"], "mime": n["mime"],
            "isProtected": n["isProtected"], "blobId": hashlib.sha1(n["content"].encode()).hexdigest()[:20],
            "attributes": n["attributes"], "parentNoteIds": n["parents"], "childNoteIds": n["children"],
            "dateModified": n["utc"], "utcDateModified": n["utc"], "utcDateCreated": n["utc"]}


class H(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def send(self, code, obj=None, ctype="application/json; charset=utf-8", raw=None):
        body = raw if raw is not None else (json.dumps(obj).encode() if obj is not None else b"")
        self.send_response(code)
        if body:
            self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def body(self):
        n = int(self.headers.get("Content-Length") or 0)
        return self.rfile.read(n) if n else b""

    def auth(self):
        if self.path.startswith("/admin/"):
            return True
        if self.headers.get("Authorization") != TOKEN:
            self.send(401, {"status": 401, "code": "NOT_AUTHENTICATED", "message": "bad token"})
            return False
        return True

    def note(self, id_):
        n = NOTES.get(id_)
        if not n or n["deleted"]:
            self.send(404, {"status": 404, "code": "NOTE_NOT_FOUND", "message": "Note not found"})
            return None
        return n

    def route(self, method):
        LOG.append((method, self.path))
        if not self.auth():
            return
        u = urlparse(self.path)
        p = u.path.rstrip("/").split("/")[1:]
        qs = {k: v[0] for k, v in parse_qs(u.query).items()}
        if p == ["admin", "dump"]:
            return self.send(200, {k: dict(v, blobId=pojo(v)["blobId"]) for k, v in NOTES.items()})
        if p[:2] == ["admin", "edit"] and method == "POST":
            n = NOTES[p[2]]
            n["content"] = self.body().decode()
            n["utc"] = now()
            return self.send(204)
        if p[0] != "etapi":
            return self.send(404, {"message": "no"})
        p = p[1:]
        if p == ["app-info"] and method == "GET":
            return self.send(200, {"appVersion": "0.106.0-mock"})
        if p == ["notes"] and method == "GET":
            q = qs.get("search", "")
            res = []
            for n in NOTES.values():
                if n["deleted"] or n["noteId"] == "root":
                    continue
                if q.startswith("#"):
                    if any(a["type"] == "label" and a["name"] == q[1:] for a in n["attributes"]):
                        res.append(n)
                elif all(w.lower() in (n["title"] + " " + n["content"]).lower() for w in q.split()):
                    res.append(n)
            if qs.get("orderBy") == "utcDateModified":
                res.sort(key=lambda n: n["utc"], reverse=qs.get("orderDirection") == "desc")
            res = res[: int(qs.get("limit", 100))]
            return self.send(200, {"results": [pojo(n) for n in res]})
        if p == ["create-note"] and method == "POST":
            b = json.loads(self.body())
            for k in ("parentNoteId", "title", "type", "content"):
                if k not in b:
                    return self.send(400, {"message": "missing " + k})
            parent = self.note(b["parentNoteId"])
            if not parent:
                return
            i = nid()
            NOTES[i] = {"noteId": i, "title": b["title"], "type": b["type"], "mime": "text/html", "content": b["content"],
                        "attributes": [], "parents": [parent["noteId"]], "children": [], "deleted": False,
                        "isProtected": False, "utc": now()}
            parent["children"].append(i)
            return self.send(201, {"note": pojo(NOTES[i]), "branch": {"branchId": nid(), "noteId": i, "parentNoteId": parent["noteId"]}})
        if p == ["attributes"] and method == "POST":
            b = json.loads(self.body())
            n = self.note(b["noteId"])
            if not n:
                return
            a = {"attributeId": nid(), "noteId": n["noteId"], "type": b["type"], "name": b["name"], "value": b.get("value", ""),
                 "isInheritable": b.get("isInheritable", False)}
            n["attributes"].append(a)
            return self.send(201, a)
        if len(p) >= 2 and p[0] == "notes":
            n = self.note(p[1])
            if not n:
                return
            if len(p) == 2 and method == "GET":
                return self.send(200, pojo(n))
            if len(p) == 2 and method == "PATCH":
                b = json.loads(self.body())
                if "title" in b:
                    n["title"] = b["title"]
                n["utc"] = now()
                return self.send(200, pojo(n))
            if len(p) == 2 and method == "DELETE":
                n["deleted"] = True
                return self.send(204)
            if len(p) == 3 and p[2] == "content" and method == "GET":
                if n["isProtected"]:
                    return self.send(400, {"status": 400, "code": "NOTE_IS_PROTECTED", "message": "protected"})
                return self.send(200, raw=n["content"].encode(), ctype=n["mime"])
            if len(p) == 3 and p[2] == "content" and method == "PUT":
                ct = self.headers.get("Content-Type", "")
                if not ct.startswith("text/plain"):
                    return self.send(400, {"message": "bad content type " + ct})
                n["content"] = self.body().decode()
                n["utc"] = now()
                return self.send(204)
        return self.send(404, {"message": "unknown " + method + " " + self.path})

    def do_GET(self): self.route("GET")
    def do_POST(self): self.route("POST")
    def do_PUT(self): self.route("PUT")
    def do_PATCH(self): self.route("PATCH")
    def do_DELETE(self): self.route("DELETE")


if __name__ == "__main__":
    # a pre-existing rich note (edited in Trilium) to check it stays read-only
    NOTES["rich1"] = {"noteId": "rich1", "title": "Rich Trilium note", "type": "text", "mime": "text/html",
                      "content": "<h2>Plan</h2><figure class=\"table\"><table><tbody><tr><td>a</td></tr></tbody></table></figure><p>Hello <span style=\"color:red\">world</span></p>",
                      "attributes": [], "parents": ["root"], "children": [], "deleted": False, "isProtected": False, "utc": now()}
    NOTES["root"]["children"].append("rich1")
    print(f"mock trilium on :{PORT}", flush=True)
    ThreadingHTTPServer((os.environ.get("MOCK_HOST", "127.0.0.1"), PORT), H).serve_forever()
