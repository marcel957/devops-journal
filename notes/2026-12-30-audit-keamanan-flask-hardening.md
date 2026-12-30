---
date: 2026-12-30
topic: Audit keamanan API Flask — rate limit login, masker rahasia, dan stok atomik
tags: [security, flask, sqlalchemy, docker, ci]
source: eksperimen
status: selesai
---

# Hardening API Flask: Rate Limit Login, Masker Rahasia, Stok Atomik

## 1 Konsep

Audit keamanan backend = cari **siapa yang bisa melewati batas tepercaya** lalu tutup di titik keputusan terakhir. Untuk API Flask kecil (proyek [[sistem-kantin]]), tiga lapis paling berdampak:

| Lapis | Masalah nyata | Perbaikan |
|---|---|---|
| Endpoint login | Brute force tanpa henti + kredensial diterima dari query string | Rate limit per IP (`flask-limiter`), tolak kredensial dari URL |
| Konfigurasi produksi | `KANTIN_SECRET_KEY`/`KANTIN_ADMIN_PASSWORD` default ikut jalan di server | Validasi saat start: non-debug + bind non-loopback wajib nilai acak |
| Integritas stok | Cek stok baca-lalu-tulis tidak atomik → oversell | `UPDATE produk SET stok = stok - :n WHERE id = :id AND stok >= :n`, tolak bila 0 baris terpengaruh |

Kunci pola: **invariant dijaga di DB, bukan di memori Python**. Gunicorn 2 worker = dua proses paralel; apa pun yang dihitung "cek dulu baru commit" bisa balapan.

## Snippet

```python
# Atomic stock decrease — 0 rows affected means insufficient stock.
from sqlalchemy import update

def potong_stok(produk_id: int, jumlah: int) -> bool:
    hasil = db.session.execute(
        update(Produk)
        .where(Produk.id == produk_id, Produk.stok >= jumlah)
        .values(stok=Produk.stok - jumlah)
    )
    return hasil.rowcount == 1

# Rate limit login (flask-limiter)
from flask_limiter import Limiter
from flask_limiter.util import get_remote_address

limiter = Limiter(get_remote_address, app=app, default_limits=[])
# @limiter.limit("5 per minute") on the /login view
```

## Error yang dipecahkan

**Gejala:** dua transaksi paralel untuk produk stok 1 — satu request 201, satu 400 di SQLite, tapi di MySQL satu WorkerError 500 (lock) dan satu `201`; dua perencanaan terpisah sama-sama memilih `TRX-001` (MAX-scan sebelum commit) → `IntegrityError` bila kepotong jadi dua baris.

**Penyebab:** stok dicek dengan `SELECT`, dipotong di objek ORM, commit belakangan. Dua request membaca nilai yang sama sebelum salah satunya commit.

**Solusi:** pindahkan cek + potong ke satu `UPDATE ... WHERE stok >= n`, jalankan dalam satu transaksi dengan `SELECT ... FOR UPDATE` di baris produk, dan biarkan unique constraint `kode` menjadi arbiter kode unik (retry sekali bila `IntegrityError`).

## Catatan

- Log: 30 tebakan login → semuanya `401`, tidak ada `429` → tanda rate limit tidak ada.
- `POST /login?username=...&password=...` → `200`: kredensial bocor ke access log (Gunicorn `--access-logfile -`).
- Endpoint bisnis sudah 401 tanpa token (kontrol positif OK), token lama gugur setelah ganti password (kontrol OK).
- Cek di repo RTK: checksum `rtk-proxy` diverifikasi sebelum unpack — pola yang sama bisa dipakai untuk imej/artifact lain.
