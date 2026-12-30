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

**Gejala:** peninjauan sumber menemukan pengecekan dan perubahan stok terpisah. Efek persis transaksi konkuren pada MySQL belum divalidasi.

**Penyebab:** stok dicek dengan `SELECT`, dipotong di objek ORM, commit belakangan. Dua request membaca nilai yang sama sebelum salah satunya commit.

**Solusi yang diusulkan:** gunakan pengurangan stok bersyarat dalam transaksi database yang sama dengan penyimpanan struk. Untuk kode struk, gunakan nomor yang dialokasikan database dan pertahankan constraint unik.

## Catatan

- Kode login tidak menerapkan rate limit; kontrol reverse proxy belum diperiksa. Pada deployment dengan beberapa worker, pembatasan perlu memakai state bersama atau diterapkan di gateway tepercaya.
- Opsi pengiriman kredensial melalui URL menimbulkan risiko pencatatan di access log. Tidak ada bukti bahwa kredensial pengguna telah tercatat atau bocor.
- Kode endpoint bisnis memeriksa token dan perubahan password membatalkan token lama lewat pemeriksaan versi kredensial.
- Cek di repo RTK: checksum `rtk-proxy` diverifikasi sebelum unpack — pola yang sama bisa dipakai untuk imej/artifact lain.
