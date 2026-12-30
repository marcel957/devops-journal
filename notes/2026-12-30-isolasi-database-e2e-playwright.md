---
date: 2026-12-30
topic: Isolasi database PostgreSQL untuk tes browser E2E
tags: [backend, postgresql, playwright, testing]
source: kerjaan
status: done
---

# Isolasi Database E2E Playwright dari Data Development

## 1 Konsep

Tes browser yang membuat akun dan booking sebaiknya memakai database sendiri, bukan database development. Satu web server tes menjalankan migrasi dan seed pada direktori/port PostgreSQL khusus; aplikasi lokal dan catatan kerja tidak ikut berubah. Status yang disimulasikan lewat SQL hanya ditulis ke database tes.

## Snippet

```js
// playwright.config.mjs: server dan data E2E terpisah dari npm run dev biasa
webServer: {
  command: 'npm run dev',
  url: 'http://localhost:5174',
  reuseExistingServer: false,
  env: { PORT: '3001', CUKUR_VITE_PORT: '5174',
    CUKUR_LOCAL_DB_DIR: '.local/e2e', CUKUR_LOCAL_DB_PORT: '55435' }
}
```

## Error yang dipecahkan

**Gejala:** Tes ulang meninggalkan akun/booking di database lokal dan bisa bertabrakan dengan rate limit persisten.

**Penyebab:** Tes awal menumpang pada server development dan PostgreSQL `.local/` yang sama.

**Solusi:** Server E2E punya port dan direktori database sendiri; helper SQL tes menunjuk hanya ke `.local/e2e`. Tes API juga memakai direktori PostgreSQL temporer per run.

## Catatan

- E2E proyek `D:\cukur` 6/6 lulus; tes integrasi API 11/11 lulus. Gateway pembayaran masih test double, bukan uji Midtrans sandbox nyata.
