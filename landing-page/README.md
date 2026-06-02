# Tetangga — Landing Page

Landing page marketing untuk aplikasi RT/RW Tetangga. Dibangun dengan HTML + Tailwind (CDN, tanpa build step) mengikuti design system dari skill `ui-ux-pro-max`.

## Preview

Cukup buka file di browser:

```bash
open index.html
```

Atau serve lokal (opsional, supaya path aset rapi):

```bash
python3 -m http.server 8080
# lalu buka http://localhost:8080
```

## Struktur

```
landing-page/
├── index.html            # Halaman lengkap (nav, hero, fitur, cara kerja, testimoni, harga, footer)
├── generate-assets.sh    # Script generate gambar via nano-banana CLI (butuh quota/billing aktif)
├── assets/
│   └── PROMPTS.md         # Prompt + nama file + ukuran tiap gambar (generate manual)
└── README.md
```

## Gambar / Aset

Saat ini hero memakai **mockup app berbasis CSS** sebagai placeholder, jadi halaman sudah tampil utuh tanpa gambar eksternal.

Untuk mengganti dengan gambar AI asli:

1. Baca **`assets/PROMPTS.md`** — berisi prompt siap pakai, nama file, dan rasio tiap aset.
2. Generate gambarnya (via Google AI Studio, billing CLI, atau generator lain).
3. Simpan ke `assets/` dengan nama file persis seperti di PROMPTS.md.
4. Ikuti instruksi swap placeholder di PROMPTS.md (#1).

> Catatan: key Gemini valid, tapi free tier untuk model image ada di `limit: 0` (error 429). Generate lewat AI Studio UI atau aktifkan billing. Detail di `assets/PROMPTS.md`.

## Design System (dari skill ui-ux-pro-max)

- **Pattern:** Community/Forum Landing (Hero → Fitur → Cara Kerja → Testimoni → CTA)
- **Tipografi:** Outfit (display) + Work Sans (body)
- **Warna:** brand teal `#0D9488` (identitas Tetangga) + warm orange `#F97316` untuk CTA
- **Style:** exaggerated minimalism — tipografi besar, banyak white space, kontras tinggi
- **CTA utama:** "Daftar via WhatsApp" (sesuai konteks Indonesia — Pak RT introduce, warga percaya)

## Catatan konten

Angka & testimoni masih **placeholder** (mis. "50+ RT siap onboard", testimoni Pak Budi). Ganti dengan data real sebelum publish. Nomor WhatsApp di CTA (`6281234567890`) juga placeholder — ganti ke nomor asli.
