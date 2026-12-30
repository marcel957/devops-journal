---
date: 2026-12-30
topic: Supabase pooler + Vercel Function: SET ROLE dari role CLI untuk migrasi
tags: [devops, supabase, postgresql, vercel, serverless]
source: kerjaan
status: done
---

# Supabase CLI Role: `SET ROLE postgres` untuk DDL yang Ditolak `cli_login_postgres`

## 1 Konsep

Supabase CLI (v3.8) memberi password sesi sementara untuk role `cli_login_postgres` lewat `supabase db dump --remote=<ref> --dry-run` (baris `export PGPASSWORD=...`). Role itu **bukan superuser** dan tidak bisa `CREATE EXTENSION` di schema `public`. Tapi ia member dari `postgres` (`pg_has_role(...,'MEMBER')=true`), jadi cukup `SET ROLE postgres` di koneksi yang sama untuk menjalankan DDL (extensi, role, grant) — tanpa perlu password database asli.

Supabase serverless di Vercel: `db.<ref>.supabase.co` IPv6-only, jadi **wajib pooler IPv4**. Host yang hidup: `aws-1-ap-southeast-1.pooler.supabase.com`; username pooler untuk role custom = `<role>.<project-ref>`.

## Snippet

```js
// cli_login_postgres -> SET ROLE postgres -> DDL + migrasi
const c = new pg.Client({ connectionString: cliUrl, ssl: { rejectUnauthorized: false } });
await c.connect();
await c.query('SET ROLE postgres');
await c.query('CREATE EXTENSION IF NOT EXISTS btree_gist');
await c.query(`CREATE ROLE app_runner LOGIN; ALTER ROLE app_runner PASSWORD '...'`);
await c.query('GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app_runner');
// Vercel DATABASE_URL (IPv4 pooler, username <role>.<ref>):
// postgresql://app_runner.<ref>:<pw>@aws-1-ap-southeast-1.pooler.supabase.com:5432/postgres
```

```json
// vercel.json — Vercel hanya menemukan function di folder api/
{ "buildCommand": "npm run build",
  "functions": { "api/index.mjs": { "includeFiles": "dist/**" } },
  "rewrites": [{ "source": "/api/:path*", "destination": "/api/index.mjs" }] }
```

```js
// api/index.mjs
import app from '../app.mjs';
export default app;
```

## Error yang dipecahkan

**Gejala:** `/api/*` 404 di production, `vercel.json` `functions: {"app.mjs": ...}` ditolak (`doesn't match any Serverless Functions inside the api directory`), migrasi `001-core.sql` gagal `permission denied to create extension "btree_gist"`, koneksi pooler `tenant/user postgres.<ref> not found` / password salah.

**Penyebab:** (1) function hanya dideteksi di `api/`; (2) `cli_login_postgres` bukan superuser; (3) `db.<ref>` IPv6-only; (4) username pooler untuk role custom harus `role.ref`, bukan `postgres.ref`.

**Solusi:** `SET ROLE postgres` → create ext + role `app_runner` + grant → URL pooler `app_runner.<ref>@aws-1-ap-southeast-1.pooler.supabase.com:5432` (tanpa `?sslmode=require`; `pg` menolak sertifikat Supabase dengan verifikasi penuh) → env secrets via `vercel env add <KEY> production` (stdin) → deploy `--prod`.

## Catatan

- Tanpa `RESEND_API_KEY`, verifikasi email dinonaktifkan (signup langsung aktif); config produksi cukup HTTPS.
- `vercel env add` menyimpan sebagai Secret (hidden), `vercel env ls` untuk daftar nama.
- Secret jangan ditulis di catatan; password role dibuat acak dan hanya disimpan di Vercel env.
