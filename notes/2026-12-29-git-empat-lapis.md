---
date: 2026-12-29
topic: Git 4 lapis dan urutan cek sebelum commit
tags: [git, version-control, habit]
source: roadmap-devops
status: selesai
---

# Git 4 Lapis: Working Directory → Staging → Local Repo → Remote

## 1 Konsep

Git menyimpan perubahan lewat 4 lapis. Paham urutannya bikin tidak panik saat
salah `git add` atau hampir commit file yang salah.

| Lapis | Isi | Perintah |
|---|---|---|
| Working Directory | file yang lagi diedit | (edit langsung) |
| Staging Area | perubahan yang dipilih untuk commit berikutnya | `git add` |
| Local Repository | riwayat permanen di `.git` | `git commit` |
| Remote Repository | salinan di GitHub | `git push` |

Kuncinya: `git commit` cuma mengambil isi Staging Area, bukan semua yang ada di
folder. Jadi cek `git status` dan `git diff --cached` sebelum commit.

## Snippet

```bash
# 1. lihat kondisi kerja
git status --short --branch
git diff                 # perubahan yang belum di-stage

# 2. pilih yang masuk commit berikutnya
git add notes/2026-12-29-git-empat-lapis.md
git diff --cached        # review yang benar-benar akan di-commit

# 3. simpan permanen + kirim ke GitHub
git commit -m "docs: catatan git 4 lapis"
git push
```

Kalau `git diff --cached` masih ada yang salah, keluarkan dari staging tanpa
menghapus filenya:

```bash
git restore --staged path/ke/file
```

## Error yang dipecahkan

**Gejala:** hampir commit file rahasia atau file yang salah karena terbiasa
`git add .` lalu langsung `git commit`.

**Penyebab:** `git add .` memasukkan semua perubahan ke Staging Area tanpa
dilihat, dan `git commit` tidak pernah menanyakan ulang.

**Solusi:** urutan cek wajib sebelum commit:

1. `git status --short` — lihat file apa saja yang berubah.
2. `git diff --cached` — baca isi yang akan di-commit.
3. Scan sekilas: ada token/password/`.env`? Kalau ada, `git restore --staged <file>`.
4. Baru `git commit` lalu `git push`.

Di repo ini urutan itu dijalankan otomatis oleh `scripts/journal.ps1`
(`status` → `diff --check` → `add` → scan rahasia → `commit` → `pull --rebase` → `push`).

## Catatan

- `.gitignore` mencegah `.env` dan kunci ikut ter-stage; tetap cek manual.
- Staging Area = amplop yang mau dikirim; working directory = meja kerja.
- Lanjut: apa yang terjadi saat `git pull --rebase` sebelum push?
