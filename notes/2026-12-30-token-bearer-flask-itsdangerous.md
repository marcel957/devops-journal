---
date: 2026-12-30
topic: Token Bearer stateless Flask + itsdangerous, sidik hash password di token, CI Docker
tags: [flask, auth, bearer-token, itsdangerous, github-actions, docker, ci]
source: kerjaan
status: selesai
---

# Token Bearer Stateless: Ganti Password = Token Lama Gugur Tanpa Tabel Session

## 1 Konsep

Login mengecek hash password, lalu server membuat **token bertanda tangan** (itsdangerous `URLSafeTimedSerializer`) berisi `{uid, username, pw}` dengan `pw = sha256(password_hash)[:16]`.

| Bagian | Tugas |
|---|---|
| Tanda tangan + `max_age` | Server bisa memverifikasi token tanpa menyimpan session di database; umur default 12 jam (`KANTIN_TOKEN_MAX_AGE`). |
| Isi `uid` + `username` | Server mencari baris `pengguna` dan memastikan username masih cocok. |
| `pw` = sidik hash password | Saat password diganti, hash berubah → sidik berubah → semua token lama otomatis ditolak. Tidak perlu tabel session/blacklist. |
| Dekorator `@wajib_login` | Membaca header `Authorization: Bearer <token>`; tidak ada / ngawur / kedaluwarsa → `401` JSON. Endpoint publik (`/`, `/demo`, `/login`) tidak diberi dekorator; 8 endpoint bisnis diberi. |

## Snippet

```python
from functools import wraps
from hashlib import sha256

from flask import current_app, g, jsonify, request
from itsdangerous import BadSignature, SignatureExpired, URLSafeTimedSerializer


def serializer_token():
    return URLSafeTimedSerializer(current_app.config["SECRET_KEY"], salt="kantin-login")


def buat_token(pengguna):
    sidik = sha256(pengguna.password_hash.encode("utf-8")).hexdigest()[:16]
    return serializer_token().dumps(
        {"uid": pengguna.id, "username": pengguna.username, "pw": sidik}
    )


def wajib_login(fungsi):
    @wraps(fungsi)
    def pembungkus(*args, **kwargs):
        header = request.headers.get("Authorization", "")
        token = header[7:].strip() if header.lower().startswith("bearer ") else ""
        if not token:
            return jsonify(message="Token tidak ada. Kirim header Authorization: Bearer <token>"), 401
        try:
            data = serializer_token().loads(
                token, max_age=current_app.config["TOKEN_MAX_AGE"]
            )
        except (SignatureExpired, BadSignature):
            return jsonify(message="Token tidak valid atau kedaluwarsa"), 401
        pengguna = db.session.get(Pengguna, data["uid"])  # + cocokkan username & sidik pw
        if pengguna is None or data.get("pw") != sidik_hash(pengguna):
            return jsonify(message="Token tidak valid atau kedaluwarsa"), 401
        g.pengguna = pengguna
        return fungsi(*args, **kwargs)

    return pembungkus
```

```bash
# login -> ambil token -> panggil endpoint bisnis
TOKEN=$(curl -sS -X POST http://127.0.0.1:5000/login \
  -H "Content-Type: application/json" \
  -d '{"username":"admin","password":"admin123"}' \
  | python -c "import sys,json;print(json.load(sys.stdin)['data']['token'])")

curl -sS http://127.0.0.1:5000/produk -H "Authorization: Bearer $TOKEN"
curl -sS http://127.0.0.1:5000/produk                       # 401 Token tidak ada

# ganti password -> token lama gugur, response berisi token baru
curl -sS -X PUT http://127.0.0.1:5000/pengguna/password \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"password_lama":"admin123","password_baru":"rahasiaBaru123"}'
```

```yaml
# .github/workflows/ci.yml (inti job docker)
jobs:
  test:
    steps:
      - run: pip install -r requirements-dev.txt
      - run: pytest -q
  docker:
    needs: test
    steps:
      - run: docker compose up -d --build
      - run: npx --yes newman@6.2.3 run postman/Sistem_Kantin.postman_collection.json -e postman/Sistem_Kantin.postman_environment.json --bail
      - run: docker compose exec -T db mysql -ukantin -pkantin_dev_password db_kantin -e "SHOW TABLES;"
      - run: docker compose down -v
```

## Error yang dipecahkan

**Gejala:**
1. `POST /login` cuma mengembalikan `dummy-token`; semua endpoint lain bisa diakses tanpa login.
2. Hash password rusak bisa "disembuhkan" saat login memakai password yang dikirim — siapa pun yang tahu username bisa masuk dengan password pilihannya sendiri.
3. Docker Desktop/WSL2 tidak bisa dipasang di laptop (tanpa hak admin), jadi `docker compose up` tidak bisa dibuktikan lokal.

**Penyebab:** token masih hiasan tanpa middleware; perbaikan hash ditaruh di jalur login; tidak ada daemon Docker di mesin.

**Solusi:**
1. Ganti token dummy dengan token itsdangerous bertanda tangan + dekorator `@wajib_login`. Sidik hash password di payload membuat token lama gugur otomatis saat password diganti; tambah `PUT /pengguna/password`.
2. Hapus perbaikan hash di jalur login; perbaiki hanya di `siapkan_admin()` saat startup dan pakai `KANTIN_ADMIN_PASSWORD` untuk seed awal.
3. Tes: fixture `client` login dulu lalu set `client.environ_base["HTTP_AUTHORIZATION"]`; fixture `client_tanpa_token` untuk uji 401; token kedaluwarsa diuji dengan `TOKEN_MAX_AGE = -1`.
4. Verifikasi Docker lewat GitHub Actions: job `test` (pytest + validasi OpenAPI) dan job `docker` (build + `up -d --build`, tunggu `GET /` sehat, Newman 10 request ke API Docker, cek tabel MySQL via `docker compose exec`, lalu `down -v`).
5. Untuk bukti lokal tanpa Docker: MySQL + Apache dari XAMPP portable, import `db_kantin.sql`, jalankan Flask, Newman 24 assertion, screenshot phpMyAdmin via Playwright.

## Catatan

- `SECRET_KEY` wajib dari env `KANTIN_SECRET_KEY` di produksi; default dev hanya untuk lokal. Jangan commit `.env`.
- Token stateless belum bisa di-revoke satu per satu tanpa ganti password — cukup untuk tugas.
- `postman project/` (repo Local View lama) di-ignore dari repo root supaya tidak jadi embedded repo.
- Docker runtime tetap belum teruji di laptop ini; buktinya ada di run CI GitHub Actions.
- Referensi: https://itsdangerous.palletsprojects.com/
