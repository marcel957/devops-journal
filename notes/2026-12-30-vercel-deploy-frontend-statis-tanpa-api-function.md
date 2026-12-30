---
date: 2026-12-30
topic: Vercel deploy frontend statis tanpa API function
tags: [devops, vercel, deployment, express]
source: kerjaan
status: done
---

# Vercel: `vercel.json` Ketat, Kalau `functions` Gagal Cocok yang Ke-deploy Cuma Statis

## 1 Konsep

Project Vercel yang punya backend Express di root (`app.mjs`) butuh entri Vercel Function. `vercel.json` → `functions` merujuk pola file yang harus cocok dengan folder `api/`. Kalau polanya tidak cocok, deploy gagal; kalau `functions` dihapus, Vite tetap ke-build dan situs jadi **frontend statis saja** — `/api/*` balas 404 tanpa error build.

Build sukses ≠ aplikasi lengkap jalan. Cek endpoint setelah deploy, bukan cuma status `Ready`.

## Snippet

```json
// vercel.json — cocokkan pola functions dengan file di folder api/ (mis. api/index.js)
{
  "$schema": "https://openapi.vercel.sh/vercel.json",
  "buildCommand": "npm run build",
  "functions": { "api/index.js": { "includeFiles": "dist/**" } }
}
```

```powershell
npx vercel --prod
Invoke-WebRequest https://<project>.vercel.app/api/health   # cek, jangan percaya "Ready" saja
npx vercel env ls                                            # pastikan env production terisi
```

## Error yang dipecahkan

**Gejala:** `vercel --prod` bilang `Ready`, halaman `/` terbuka normal, tapi `/api/health`, `/api/config`, `/api/branches` semuanya 404.

**Penyebab:** `vercel.json` cuma berisi `buildCommand`; tidak ada `functions` dan folder `api/` kosong, jadi Vercel hanya men-deploy `dist/` statis. (Upaya mengembalikan `functions: { "app.mjs": ... }` gagal: `The pattern "app.mjs" defined in functions doesn't match any Serverless Functions inside the api directory`.)

**Solusi:** buat entri function di `api/` (atau ekspor handler Express dari sana), cocokkan pola `functions` di `vercel.json`, isi env production (`DATABASE_URL`, `BETTER_AUTH_SECRET`, `CREDENTIAL_ENCRYPTION_KEY`, `RESEND_API_KEY`, `EMAIL_FROM`, `APP_URL`), migrate DB, lalu deploy ulang dan verifikasi `/api/health`.

## Catatan

- Project `cukur` di `https://cukur-phi.vercel.app` sudah ter-deploy (commit `e989ecb`) tapi masih statis; blocker: koneksi Supabase, secret, entry function.
- `vercel env ls` kosong; preview deployment malah mengarah ke halaman login Vercel (Deployment Protection).
- `vercel git connect` gagal: perlu GitHub integration di dashboard Vercel dulu.
- `vercel build` lokal gagal di Windows karena EPERM symlink cache builder; build di mesin Vercel tetap jalan.
