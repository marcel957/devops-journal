---
date: 2026-12-30
topic: Cek .env tidak ter-push, .gitignore diperketat, git check-ignore
tags: [git, gitignore, security, dotenv]
source: eksperimen
status: selesai
---

# `.env` Tidak Ter-push: Buktikan Dulu, Baru Kunci dengan `.gitignore`

## 1 Konsep

`.env` menyimpan rahasia lokal (password DB, secret key) dan **tidak boleh masuk repo**. Yang boleh di-commit adalah template `.env.example` berisi placeholder.

| Hal | Fakta |
|---|---|
| `.gitignore` | Hanya mencegah file **baru** ikut ter-track. Tidak menghapus `.env` yang sudah terlanjur di-commit/push. |
| Cek file ter-track | `git ls-files` (hanya file yang benar-benar ada di repo) — bukan `Get-ChildItem` yang menampilkan file lokal. |
| Cek riwayat | `git log --all --name-only -- .env` — memastikan `.env` tidak pernah masuk commit lama. |
| Uji aturan ignore | `git check-ignore -v .env backend/.env` — menunjukkan baris `.gitignore` yang memblokir. |
| Kalau sudah terlanjur ter-push | `git rm --cached .env` → commit → **rewrite history** (`git filter-repo`/BFG) → force push → **rotasi semua rahasia** karena sudah bocor. |
| `.env.example` | Aman di-commit: isinya placeholder (`GANTI_INI`), bukan rahasia asli. |

Pola `.gitignore` yang dipakai proyek `sistem-kantin`:

```gitignore
# Rahasia — jangan pernah commit .env asli (hanya template .env.example)
.env
.env.*
*.env
**/.env
**/.env.*
!.env.example
```

## Snippet

```bash
# 1) buktikan tidak ada .env di repo yang ter-push
git ls-files | grep -E '(^|/)\.env'          # harusnya cuma .env.example
git log --all --name-only --pretty=format: | sort -u | grep -E '(^|/)\.env'
git ls-remote --heads origin

# 2) uji aturan .gitignore (harus terblokir; .env.example tidak boleh terblokir)
git check-ignore -v .env backend/.env .env.local prod.env
git check-ignore -v --no-index .env.example  # tidak match = tetap boleh di-commit

# 3) verifikasi file yang benar-benar akan ikut commit
git status --short
git add .gitignore && git commit -m "chore: perketat .gitignore untuk file .env" && git push
```

```powershell
# versi PowerShell untuk daftar file ter-track
git ls-files | Select-String -Pattern '(^|/)\.env'
```

## Error yang dipecahkan

**Gejala:** user melihat file mirip `.env` di halaman GitHub `sistem-kantin` dan mengira rahasia ter-push.

**Penyebab:** yang tampil di root repo adalah `.env.example` (template placeholder), bukan `.env` asli. Di working tree juga tidak ada `.env`; `.gitignore` sudah punya `.env` dan `.env.*`.

**Solusi:**
1. Verifikasi dengan `git ls-files`, riwayat `git log --all`, dan `git ls-remote --heads` → tidak ada `.env` di repo maupun riwayat; satu-satunya file `env` adalah `.env.example`.
2. Perketat `.gitignore`: tambah `*.env`, `**/.env`, `**/.env.*`, tetap dengan pengecualian `!.env.example` (urutan pengecualian harus di bawah pola ignore).
3. Uji `git check-ignore -v` untuk `.env`, `backend/.env`, `.env.local`, `api/.env.production`, `prod.env` → semua terblokir; `.env.example` tetap ter-track.
4. Commit `9c07e71`, push, CI GitHub Actions hijau (run `52702388679`).

## Catatan

- `.env.example` sengaja dipertahankan karena dipakai README, CI, dan `tests/test_packaging.py`.
- Kalau suatu hari `.env` asli benar-benar ter-push: mengubah `.gitignore` saja tidak cukup — file tetap ada di history; wajib rewrite history + rotasi kredensial.
- Referensi: `git help gitignore`, `git help check-ignore`.
