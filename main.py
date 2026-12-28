"""Trang chuỗi ngày: ai có link cũng xem được, chỉ người có mã sửa mới ghi được."""
import hmac
import os
import re
from datetime import date, datetime, timedelta, timezone

from flask import Flask, jsonify, request, send_from_directory

app = Flask(__name__, static_folder=None)
app.config["MAX_CONTENT_LENGTH"] = 256 * 1024
KEY = os.environ.get("EDIT_KEY", "")
if len(KEY) < 16:
    raise RuntimeError("EDIT_KEY phải dài ít nhất 16 ký tự")
VN = timezone(timedelta(hours=7))
FIELDS = {"beer", "late", "note"}


class Store:
    """Mỗi tháng là một tài liệu Firestore: months/2026-12 = {days: {"27": {beer, late, note}}}"""

    def __init__(self):
        from google.cloud import firestore

        self.fs = firestore
        self.db = firestore.Client()

    def read(self):
        return {d.id: d.to_dict() for d in self.db.collection("months").stream()}

    def merge(self, by_month):
        batch = self.db.batch()
        for month, days in by_month.items():
            batch.set(self.db.collection("months").document(month), {"days": days}, merge=True)
        batch.commit()


store = None


def get_store():
    global store
    if store is None:
        store = Store()
    return store


def can_edit():
    return hmac.compare_digest(request.headers.get("X-Edit-Key", "").encode(), KEY.encode())


def check(changes):
    """Trả về {tháng: {ngày: {...}}}, hoặc ném ValueError nếu dữ liệu sai."""
    if not isinstance(changes, dict) or not 0 < len(changes) <= 1200:
        raise ValueError("Danh sách ngày không hợp lệ")
    today, out = datetime.now(VN).date(), {}
    for k, rec in changes.items():
        if not re.fullmatch(r"20\d\d-\d\d-\d\d", k, re.ASCII):
            raise ValueError("Ngày không hợp lệ")
        if date.fromisoformat(k) > today:
            raise ValueError("Không ghi được ngày tương lai")
        if not isinstance(rec, dict) or not rec or set(rec) - FIELDS:
            raise ValueError("Mục ghi không hợp lệ")
        for f in ("beer", "late"):
            v = rec.get(f)
            if v is not None and (type(v) is not int or v not in (0, 1)):
                raise ValueError("Giá trị phải là 0, 1 hoặc null")
        n = rec.get("note")
        if n is not None and (not isinstance(n, str) or len(n) > 120):
            raise ValueError("Ghi chú quá dài")
        out.setdefault(k[:7], {})[k[8:]] = rec
    return out


@app.get("/")
def page():
    return send_from_directory(app.root_path, "index.html", max_age=0)


@app.get("/api/months")
def months():
    edit, data = can_edit(), get_store().read()
    if not edit:  # Người xem không bao giờ nhận được ghi chú
        data = {
            m: {"days": {d: {f: r.get(f) for f in ("beer", "late")} for d, r in (v.get("days") or {}).items()}}
            for m, v in data.items()
        }
    return jsonify(edit=edit, months=data)


@app.post("/api/days")
def save():
    if not can_edit():
        return jsonify(error="Link này chỉ để xem"), 403
    try:
        by_month = check((request.get_json(silent=True) or {}).get("changes"))
    except ValueError as e:
        return jsonify(error=str(e)), 400
    get_store().merge(by_month)
    return jsonify(ok=True)


@app.after_request
def headers(r):
    r.headers["Referrer-Policy"] = "no-referrer"
    r.headers["X-Content-Type-Options"] = "nosniff"
    r.headers["X-Robots-Tag"] = "noindex, nofollow"
    if request.path.startswith("/api/"):
        r.headers["Cache-Control"] = "no-store"
    return r
