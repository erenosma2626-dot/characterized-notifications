"""
macOS bildirim veritabanından bildirim okuma (Adım 1'deki testin tekrar kullanılabilir hali).

Veritabanını doğrudan açmaz; -wal/-shm yan dosyalarıyla birlikte geçici bir kopyasını okur.
Terminal'e (veya uygulamayı çalıştıran programa) Full Disk Access gerekir.
"""

import glob
import os
import plistlib
import shutil
import sqlite3
import tempfile
from datetime import datetime, timezone

APPLE_EPOCH_OFFSET = 978307200  # Apple saati 2001-01-01'den başlar
DB_PATH = os.path.expanduser("~/Library/Group Containers/group.com.apple.usernoted/db2/db")

# Uygulama kimliği → kulağa okunacak isim
APP_NAMES = {
    "net.whatsapp.whatsapp": "WhatsApp",
    "com.apple.mobilesms": "Mesajlar",
    "com.apple.mail": "Mail",
    "com.apple.ical": "Takvim",
    "com.apple.reminders": "Anımsatıcılar",
    "com.tinyspeck.slackmacgap": "Slack",
    "com.microsoft.teams2": "Teams",
}


def _find_db():
    if os.path.exists(DB_PATH):
        return DB_PATH
    old = glob.glob("/private/var/folders/*/*/0/com.apple.notificationcenter/db2/db")
    return old[0] if old else None


def parse_title(title):
    """
    WhatsApp grup başlığı "~ Kişi — Grup" biçiminde gelir; '~' kişinin rehberde kayıtlı olmadığını gösterir.
    Dönüş: (gönderen, grup veya None)
    """
    title = (title or "").strip()
    if " — " in title:
        sender, group = title.split(" — ", 1)
        return sender.lstrip("~ ").strip(), group.strip()
    return title.lstrip("~ ").strip(), None


def read_recent(limit=10):
    """Son `limit` bildirimi en yeniden eskiye doğru sözlük listesi olarak döndürür."""
    src = _find_db()
    if not src:
        raise FileNotFoundError("Bildirim veritabanı bulunamadı (Full Disk Access verildi mi?)")
    tmp = tempfile.mkdtemp(prefix="cn_db_")
    try:
        for suffix in ("", "-wal", "-shm"):
            if os.path.exists(src + suffix):
                shutil.copy2(src + suffix, os.path.join(tmp, "db" + suffix))
        con = sqlite3.connect(os.path.join(tmp, "db"))
        rows = con.execute(
            """SELECT record.rec_id, app.identifier, record.data, record.delivered_date
               FROM record JOIN app ON record.app_id = app.app_id
               ORDER BY record.delivered_date DESC LIMIT ?""",
            (limit,),
        ).fetchall()
        con.close()
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    out = []
    for rec_id, app_id, blob, delivered in rows:
        try:
            d = plistlib.loads(blob)
        except Exception:
            continue
        req = d.get("req", {}) if isinstance(d, dict) else {}
        title = req.get("titl") or ""
        if req.get("subt"):
            title = f"{title} — {req['subt']}" if title else req["subt"]
        sender, group = parse_title(title)
        ts = d.get("date", delivered) if isinstance(d, dict) else delivered
        out.append({
            "id": rec_id,
            "app_id": app_id,
            "app": APP_NAMES.get(app_id, app_id.split(".")[-1]),
            "sender": sender,
            "group": group,
            "body": (req.get("body") or "").strip(),
            "time": datetime.fromtimestamp(float(ts) + APPLE_EPOCH_OFFSET, tz=timezone.utc).astimezone()
            if ts is not None else None,
        })
    return out
