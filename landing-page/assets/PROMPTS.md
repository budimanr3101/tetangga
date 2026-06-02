# Prompt Aset Gambar — Landing Page Tetangga

Generate gambar berikut, lalu simpan ke folder **`landing-page/assets/`** dengan **nama file persis** seperti tertera. `index.html` sudah menunjuk ke nama-nama ini, jadi tinggal taruh filenya dan gambar langsung tampil.

> **Catatan kuota:** key kamu valid, tapi free tier Google untuk model image (`gemini-3.1-flash-image`) ada di `limit: 0` (error 429). Opsi:
> - Generate via [Google AI Studio](https://aistudio.google.com) (UI web) lalu unduh.
> - Atau aktifkan billing di Google Cloud agar quota CLI terbuka, lalu jalankan `./generate-assets.sh`.
> - Atau pakai generator gambar lain — yang penting nama file & rasio sesuai tabel di bawah.

## Brand anchor (tempel di SETIAP prompt biar konsisten)

```
clean modern flat vector illustration, brand colors teal #0D9488 with warm orange #F97316 accents,
soft rounded shapes, friendly Indonesian residential neighborhood (RT/RW) vibe, lots of white space,
minimal, high quality, no text, no watermark
```

---

## Daftar aset

| # | Nama file | Ukuran | Rasio | Dipakai di | Transparan? |
|---|-----------|--------|-------|------------|-------------|
| 1 | `app-preview.png` | 2K | 9:16 | Hero — layar dalam mockup HP | Tidak |
| 2 | `og-image.jpg` | 2K | 16:9 | Meta Open Graph (preview share WA/sosmed) | Tidak |
| 3 | `community.png` | 1K | 4:3 | (Opsional) seksi "Cara Kerja" | Tidak |
| 4 | `mascot.png` | 1K | 1:1 | (Opsional) maskot, footer/hero | Ya (PNG) |

---

## 1. `app-preview.png` — Screenshot aplikasi (Hero)

**Ukuran:** 2K · **Rasio:** 9:16 (potret, untuk dalam frame HP)

```
Smartphone app UI screenshot for an Indonesian neighborhood community app called "Tetangga".
Vertical mobile screen showing three stacked cards: (1) an announcement card "Kerja bakti Minggu"
with a small read-count, (2) a dues/iuran payment card with a teal progress bar at about 82 percent,
(3) a community board snippet. Clean light UI, teal #0D9488 primary with warm orange #F97316 accents,
rounded cards, soft shadows, Work Sans / Outfit style typography, lots of white space, high quality,
realistic app mockup, no device frame (screen content only).
```

CLI:
```bash
nano-banana "<prompt di atas>" -s 2K -a 9:16 -o app-preview -d ./assets
```

**Cara pasang di `index.html`:** cari blok `data-asset="app-preview"` di dalam hero. Ganti seluruh `<div data-asset="app-preview" ...>...</div>` dengan:
```html
<img src="./assets/app-preview.png" alt="Tampilan aplikasi Tetangga" class="w-full h-full object-cover" />
```

---

## 2. `og-image.jpg` — Gambar share (Open Graph)

**Ukuran:** 2K · **Rasio:** 16:9 (landscape)

```
Hero banner illustration for "Tetangga", an Indonesian RT/RW neighborhood management app.
A friendly smartphone in the center showing a simple app interface, surrounded by neighborhood
elements: small houses, smiling residents, chat bubbles, and a coin/payment icon. Teal #0D9488
and warm orange #F97316 palette, flat modern vector style, soft rounded shapes, plenty of negative
space on the sides for safe cropping, high quality, no text, no watermark.
```

CLI:
```bash
nano-banana "<prompt di atas>" -s 2K -a 16:9 -o og-image -d ./assets
```

**Pasang:** otomatis dipakai meta tag `og:image` (sudah ada di `<head>`). Tidak perlu edit HTML.

---

## 3. `community.png` — Ilustrasi komunitas (opsional)

**Ukuran:** 1K · **Rasio:** 4:3

```
Illustration of Indonesian neighbors connected through a phone app: a friendly Pak RT figure and
several warga (residents) of different ages, houses behind them, chat bubbles and a shared bulletin
board floating above, warm welcoming community mood. Teal #0D9488 and warm orange #F97316, flat
modern vector style, soft rounded shapes, white background, high quality, no text.
```

CLI:
```bash
nano-banana "<prompt di atas>" -s 1K -a 4:3 -o community -d ./assets
```

**Pasang:** Sudah diintegrasikan di seksi "Cara Kerja" (`id="cara-kerja"`). Image muncul di kanan, 3 langkah di kiri. Responsive di mobile (image di bawah).

---

## 4. `mascot.png` — Maskot rumah (opsional, transparan)

**Ukuran:** 1K · **Rasio:** 1:1 · **Transparan (PNG, background bening)**

```
Cute friendly house mascot character with a warm smile, small arms waving hello, simple rounded
geometry, mascot for an Indonesian neighborhood community app. Teal #0D9488 body with warm orange
#F97316 roof accent, flat modern vector style, soft shapes, high quality, no text.
```

CLI (flag `-t` = green screen lalu auto-remove background, butuh `brew install ffmpeg imagemagick`):
```bash
nano-banana "<prompt di atas>" -t -o mascot -d ./assets
```

**Pasang (opsional):** cocok di hero atau footer. Bilang aja kalau mau aku selipkan.

---

## Setelah semua gambar masuk ke `assets/`

1. Pastikan nama file persis: `app-preview.png`, `og-image.png`, `community.png`, `mascot.png`.
2. Edit `index.html`: ganti placeholder `data-asset="app-preview"` (lihat instruksi #1 di atas).
3. Buka `index.html` di browser untuk cek hasilnya.

Kalau kamu sudah taruh gambarnya dan mau aku yang rapikan integrasi ke HTML (object-fit, posisi, opsional community/mascot), tinggal kasih tahu — aku beresin.
