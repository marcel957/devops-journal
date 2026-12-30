---
date: 2026-12-31
topic: Fixed bottom nav, safe-area, dan grid overflow di CSS mobile
tags: [css, responsive, mobile, viewport, playwright]
source: kerjaan
status: done
---

# Fixed Dock Mobile: `safe-area-inset-bottom` dan Grid yang Tidak Mau Menyusut

## 1 Konsep

Elemen `position:fixed` (bottom dock, chat composer, snackbar) tidak ikut alur dokumen, jadi ia **menimpa** apa pun yang ada di bawahnya. Dua hal yang harus selalu aktif untuk dock bawah:

1. Halaman terakhir punya padding bawah ≥ tinggi dock + jarak aman.
2. `bottom` ditambah `env(safe-area-inset-bottom)` supaya tidak ketutup home indicator iPhone.

Yang sering terlewat: grid item **tidak menyusut di bawah min-content** kecuali kolomnya `minmax(0,1fr)` dan anaknya `min-width:0`. Itu penyebab "konten melebihi layar di 320px" walaupun `body` set `overflow:hidden`.

## Snippet

```css
/* dock bawah yang tidak menimpa konten */
.mobile-dock {
  position: fixed;
  left: 12px; right: 12px;
  bottom: calc(12px + env(safe-area-inset-bottom, 0px));
}

/* beri ruang yang sama di akhir halaman */
.content-page,
.detail-page,
.site-footer {
  padding-bottom: calc(104px + env(safe-area-inset-bottom, 0px));
}

/* grid yang benar-benar boleh menyusut */
.message-layout {
  display: grid;
  grid-template-columns: minmax(0, 1fr); /* di mobile */
}
.conversation-head,
.conversation-body,
.compose { min-width: 0; }
```

```js
// Playwright: deteksi overlap dock vs konten
const dock = document.querySelector('.mobile-dock').getBoundingClientRect();
const hits = [...document.querySelectorAll('main *')].filter(el => {
  const b = el.getBoundingClientRect();
  return b.bottom > dock.top && b.top < dock.bottom;
});
```

## Error yang dipecahkan

**Gejala:** Di viewport 390px, footer dan tombol aksi halaman tertutup dock navigasi; di 320px halaman `/pesan` melebar (`scrollWidth` 326 > 320) walau terlihat normal di 390px.

**Penyebab:** (1) Dock `position:fixed` tanpa padding-bawah halaman yang cukup. (2) `.message-layout` dipaksa `grid-template-columns:1fr`, sehingga kolom mengambil min-content dan `conversation` menjadi lebih lebar dari parent; `overflow:hidden` menyembunyikan gejala di layar lebar.

**Solusi:** Tambah `env(safe-area-inset-bottom)` ke `bottom` dock dan padding bawah halaman; ganti kolom grid mobile ke `minmax(0,1fr)` serta `min-width:0` pada anak-anaknya. Verifikasi di 320/360/390/1280px lewat Playwright (cek `documentElement.scrollWidth` dan bounding-box overlap).

## Catatan

- `env(safe-area-inset-bottom)` bernilai 0 di desktop, jadi aman dipakai tanpa media query tambahan.
- Cek `scrollWidth > clientWidth` jauh lebih cepat daripada memeriksa tiap elemen; hanya untuk detail pakai overlap bounding box.
- Skala teks ikut penting: label 7.5px di kartu tiket tidak "menumpuk", tapi tidak terbaca — di mobile floor-kan di ~10px untuk label dan ~12.5px untuk isi.
