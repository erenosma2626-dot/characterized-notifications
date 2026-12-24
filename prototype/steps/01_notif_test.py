#!/usr/bin/env python3
"""
Adım 1 — Geç/kal testi: macOS bildirim veritabanı okunabiliyor mu?

Ne yapar:
  1. macOS sürümünü yazdırır.
  2. Bildirim veritabanını bulur (Sequoia+ yeni yer, eskiyse eski yer).
  3. Veritabanını GEÇİCİ bir klasöre kopyalar (orijinale asla dokunmaz).
  4. Son 15 bildirimi: uygulama | zaman | başlık | gövde olarak listeler.

Çalıştırma (repo kök klasöründen):  python3 steps/01_notif_test.py
"""

import glob
import os
import platform
import plistlib
import shutil
import sqlite3
import sys
import tempfile
from datetime import datetime, timezone

# Apple tarihleri 2001-01-01'den itibaren saniye olarak tutar (Unix'ten 978307200 sn sonra)
APPLE_EPOCH_OFFSET = 978307200

NEW_PATH = os.path.expanduser(
    "~/Library/Group Containers/group.com.apple.usernoted/db2/db"
)


def find_db():
    """Veritabanının yerini bul: önce yeni (Sequoia+) yer, sonra eski yer."""
    if os.path.exists(NEW_PATH):
        return NEW_PATH
    # Eski macOS sürümlerinde: /private/var/folders/.../0/com.apple.notificationcenter/db2/db
    old = glob.glob("/private/var/folders/*/*/0/com.apple.notificationcenter/db2/db")
    return old[0] if old else None


def copy_db(src):
    """DB + yan dosyaları (-wal, -shm) geçici klasöre kopyala. En taze kayıtlar -wal'dadır."""
    tmp = tempfile.mkdtemp(prefix="notif_test_")
    for suffix in ("", "-wal", "-shm"):
        if os.path.exists(src + suffix):
            shutil.copy2(src + suffix, os.path.join(tmp, "db" + suffix))
    return os.path.join(tmp, "db"), tmp


def decode_record(blob):
    """Her bildirimin içeriği ikili (binary) plist olarak saklanır; onu sözlüğe çevir."""
    try:
        d = plistlib.loads(blob)
    except Exception:
        return None, None, None
    req = d.get("req", {}) if isinstance(d, dict) else {}
    title = req.get("titl") or ""
    sub = req.get("subt") or ""
    body = req.get("body") or ""
    if sub:
        title = f"{title} — {sub}" if title else sub
    date = d.get("date") if isinstance(d, dict) else None
    return title, body, date


def fmt_time(apple_ts):
    if apple_ts is None:
        return "?"
    try:
        dt = datetime.fromtimestamp(float(apple_ts) + APPLE_EPOCH_OFFSET, tz=timezone.utc)
        return dt.astimezone().strftime("%d.%m %H:%M")
    except Exception:
        return "?"


def main():
    print(f"macOS sürümü: {platform.mac_ver()[0]}")
    print(f"Python: {sys.executable}\n")

    db = find_db()
    if not db:
        print("❌ Veritabanı bulunamadı. (Ya yeri değişti ya da klasörü görme izni yok.)")
        print("   → Terminal'e Full Disk Access verip Terminal'i kapatıp yeniden aç.")
        sys.exit(1)
    print(f"Veritabanı yeri: {db}")

    try:
        local_db, tmp = copy_db(db)
    except PermissionError:
        print("\n❌ KAL (şimdilik): Dosya var ama okuma izni yok.")
        print("   → Sistem Ayarları > Gizlilik ve Güvenlik > Tam Disk Erişimi > Terminal'i aç,")
        print("     sonra Terminal'i tamamen kapatıp (Cmd+Q) yeniden aç ve tekrar çalıştır.")
        sys.exit(1)

    try:
        con = sqlite3.connect(local_db)
        rows = con.execute(
            """
            SELECT app.identifier, record.data, record.delivered_date
            FROM record JOIN app ON record.app_id = app.app_id
            ORDER BY record.delivered_date DESC
            LIMIT 15
            """
        ).fetchall()
    except sqlite3.DatabaseError as e:
        print(f"\n❌ Dosya kopyalandı ama okunamadı: {e}")
        print("   (Şifreli olabilir ya da tablo yapısı değişmiş olabilir — bu çıktıyı Claude'a gönder.)")
        sys.exit(1)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    if not rows:
        print("\n⚠️  Veritabanı okundu ama içinde bildirim yok.")
        print("   Kendine bir mesaj at / bir bildirim gelmesini bekle ve tekrar dene.")
        sys.exit(0)

    print(f"\n✅ GEÇTİ — son {len(rows)} bildirim:\n")
    for app_id, blob, delivered in rows:
        title, body, date = decode_record(blob)
        when = fmt_time(date if date is not None else delivered)
        body_short = (body or "").replace("\n", " ")
        if len(body_short) > 80:
            body_short = body_short[:77] + "..."
        print(f"[{when}] {app_id}")
        print(f"    başlık: {title or '-'}")
        print(f"    gövde : {body_short or '-'}\n")


if __name__ == "__main__":
    main()
