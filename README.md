# devops-journal

Catatan belajar **DevOps & backend** â€” terbuka, pendek, satu konsep per catatan.

Format tiap catatan: **1 konsep + snippet + error yang dipecahkan**, cukup ditulis
10â€“15 menit. Bahannya dari kuliah, roadmap DevOps, atau kerjaan sehari-hari.

## Isi repo

| Path | Fungsi |
|---|---|
| [`notes/`](notes/) | Catatan: `YYYY-MM-DD-<slug>.md` |
| [`notes/_template.md`](notes/_template.md) | Template catatan baru |
| [`scripts/journal.ps1`](scripts/journal.ps1) | Helper: cek git â†’ commit â†’ `pull --rebase` â†’ push |
| [`journal.cmd`](journal.cmd) | Pembungkus cepat untuk PowerShell/cmd |
| [`.githooks/pre-commit`](.githooks/pre-commit) | Cek otomatis sebelum commit (rahasia, `.env`, file besar, `diff --check`) |

## Cara pakai

```powershell
# 1. tulis catatan baru dari notes/_template.md -> notes/YYYY-MM-DD-<slug>.md
# 2. commit + push lewat helper:
.\journal.cmd "note: git 4 lapis"

# atau panggil script langsung:
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\journal.ps1 -Message "note: git 4 lapis"
```

Urutan yang dijalankan helper sebelum commit:

1. `git status --short --branch`
2. cek branch (tidak detached)
3. `git diff --check` (whitespace / conflict marker)
4. `git add -A`
5. cek perubahan ter-stage: `git diff --cached --check`, file terlarang (`.env`, `*.key`, `*.pem`, kunci SSH), file > 1 MB, dan pola rahasia (token GitHub/AWS/OpenAI/Google/Slack, private key, assignment password/secret)
6. `git diff --cached --stat`
7. `git commit -m "<pesan>"`
8. `git fetch` â†’ `git pull --rebase` â†’ `git push -u origin HEAD`

Hook `.githooks/pre-commit` menjalankan scan yang sama, jadi `git commit` manual
pun tetap dicek. Jangan pakai `--no-verify` untuk melewati cek.

## Aturan catatan

- Satu catatan = satu konsep. Judul jelas, tanggal di nama file.
- Snippet harus bisa dijalankan ulang; jangan taruh token/password asli â€” pakai
  placeholder (`<token>`, `GANTI_INI`).
- Bagian "Error yang dipecahkan" wajib: gejala, penyebab, solusi.
- Catatan baru â†’ tambahkan baris di tabel Daftar catatan di bawah.

## Daftar catatan

| Tanggal | Topik |
|---|---|
| 2026-12-29 | [Git 4 Lapis: Working Directory â†’ Staging â†’ Local Repo â†’ Remote](notes/2026-12-29-git-empat-lapis.md) |
| 2026-12-29 | [Install Windows 10 di VMware Workstation 16 (Easy Install)](notes/2026-12-29-instalasi-win10-vmware.md) |
| 2026-12-29 | [Docker Multi-Stage + Compose: API dan PostgreSQL Baru Jalan Setelah Keduanya Sehat](notes/2026-12-29-docker-compose-papibros.md) |
| 2026-12-30 | [Token Bearer Stateless: Ganti Password = Token Lama Gugur Tanpa Tabel Session](notes/2026-12-30-token-bearer-flask-itsdangerous.md) |
| 2026-12-30 | [`.env` Tidak Ter-push: Buktikan Dulu, Baru Kunci dengan `.gitignore`](notes/2026-12-30-gitignore-env-tidak-terpush.md) |
| 2026-12-30 | [Hardening API Flask: Rate Limit Login, Masker Rahasia, Stok Atomik](notes/2026-12-30-audit-keamanan-flask-hardening.md) |
| 2026-12-30 | [Vercel: `vercel.json` Ketat, Kalau `functions` Gagal Cocok yang Ke-deploy Cuma Statis](notes/2026-12-30-vercel-deploy-frontend-statis-tanpa-api-function.md) |
| 2026-12-30 | [Supabase CLI Role: `SET ROLE postgres` untuk DDL yang Ditolak `cli_login_postgres`](notes/2026-12-30-supabase-pooler-vercel-function-set-role.md) |
| 2026-12-30 | [Isolasi Database E2E Playwright dari Data Development](notes/2026-12-30-isolasi-database-e2e-playwright.md) |
| 2026-12-31 | [Fixed Dock Mobile: safe-area-inset-bottom dan Grid yang Tidak Mau Menyusut](notes/2026-12-31-fixed-dock-mobile-css-safe-area.md) |
