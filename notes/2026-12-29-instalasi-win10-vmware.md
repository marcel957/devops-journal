---
date: 2026-12-29
topic: Install Windows 10 di VMware Workstation 16 (Easy Install)
tags: [vmware, virtualisasi, windows, iso, python-docx]
source: kuliah
status: selesai
---

# Install Windows 10 di VMware Workstation 16 lewat Easy Install

## 1 Konsep

VMware Workstation bisa memasang Windows 10 otomatis (Easy Install) cukup dari
file ISO. Alurnya: buat VM baru -> tunjuk file ISO -> isi versi Windows ->
atur disk & hardware -> Finish, lalu VMware yang mengurus proses setup.

| Bagian | Nilai di sesi ini |
|---|---|
| Aplikasi | VMware Workstation 16 Pro |
| ISO | Win10_22H2_English_x64.iso |
| Versi | Windows 10 Pro |
| Lokasi VM | D:\ |
| RAM | 3072 MB (naik dari 2 GB) |
| Hard disk | 70 GB, split |
| Akun | User, password kosong |

## Snippet

```text
1. Create a New Virtual Machine > Typical
2. Installer disc image file (iso) > Browse > Win10_22H2_English_x64.iso
3. Easy Install: Windows 10 Pro, Full name User, password kosong > Next > Yes
4. Nama: Windows 10 and later x64, Location D:\
5. Maximum disk size 70 GB, Split virtual disk into multiple files
6. Customize Hardware > Memory 3072 MB > Close > Finish
7. Tunggu Creating Disk -> Setup is starting -> Installing Windows -> desktop
```

## Error yang dipecahkan

**Gejala:** muncul peringatan "You did not enter a Windows product key" saat
Easy Install, lalu setelah reboot layar biru "Leave everything to us".

**Penyebab:** product key dikosongkan (wajar untuk instalasi uji coba); layar
biru itu bagian OOBE Windows yang sedang menyelesaikan pengaturan.

**Solusi:** klik Yes untuk lanjut tanpa product key; biarkan "Leave everything
to us" berjalan sampai desktop tampil dan VMware Tools selesai terpasang.
Jangan matikan VM di tengah proses.

## Catatan

- Hasil sesi: dokumen Word `Panduan Instalasi Windows 10 di VMware Workstation.docx`
  di folder Screenshots (25 langkah, 3 tangkapan layar per halaman A4, dibuat
  dengan python-docx).
- 30 file PNG di folder ternyata 25 gambar unik; 5 duplikat dilewati.
- Terkait: [[vmware-16-2-1-terpasang]], [[vmware-vs-virtualbox]].
