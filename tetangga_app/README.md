# Tetangga App

Platform manajemen komunitas multi-tenant untuk perumahan, apartemen, dan kampung di Indonesia. Satu aplikasi untuk menggantikan grup WhatsApp yang berantakan.

---

## Daftar Isi

- [Tentang Aplikasi](#tentang-aplikasi)
- [Tipe Komunitas](#tipe-komunitas)
- [Onboarding & Registrasi](#onboarding--registrasi)
- [Sistem Role & Permission](#sistem-role--permission)
- [Fitur Lengkap](#fitur-lengkap)
  - [Papan Warga (Community Board)](#1-papan-warga-community-board)
  - [Pengumuman Resmi](#2-pengumuman-resmi)
  - [Iuran (Keuangan)](#3-iuran-keuangan)
  - [Marketplace (Dagangan)](#4-marketplace-dagangan)
  - [Laporan Darurat](#5-laporan-darurat)
  - [Lainnya (Pengaturan & Admin)](#6-lainnya-pengaturan--admin)
- [Arsitektur Teknis](#arsitektur-teknis)
- [Setup Development](#setup-development)
- [Database & Migrations](#database--migrations)

---

## Tentang Aplikasi

Tetangga App adalah platform modular yang memungkinkan setiap komunitas (tenant) memiliki:

- Data terisolasi penuh (Row-Level Security)
- Branding sendiri (warna, logo, nama komunitas)
- Terminologi yang bisa dikustomisasi (Blok/Tower/RT)
- Modul fitur yang bisa di-enable/disable per komunitas
- Role dan permission yang bisa dikonfigurasi

Setiap komunitas mendapat kode undangan unik. Warga mendaftar menggunakan kode tersebut dan menunggu persetujuan admin sebelum bisa mengakses fitur.

---

## Tipe Komunitas

| Tipe | Struktur Unit | Contoh |
|------|---------------|--------|
| **Cluster** | Blok + Nomor | Blok A No. 12 |
| **Apartment** | Tower + Lantai + Unit | Tower B Lt. 15 Unit 3 |
| **Kampung** | RT + RW + Nomor | RT 03/RW 07 No. 5 |

Terminologi otomatis menyesuaikan tipe komunitas. Misalnya "unit" ditampilkan sebagai "Blok" di cluster, "Unit" di apartemen, dan "Rumah" di kampung.

---

## Onboarding & Registrasi

### Alur Pendaftaran Warga Baru

```
┌─────────────┐     ┌──────────────┐     ┌─────────────┐     ┌──────────────┐
│  Buka App   │────▶│  Klik Daftar │────▶│  Isi Form   │────▶│  Menunggu    │
│  (Login)    │     │              │     │  Registrasi │     │  Approval    │
└─────────────┘     └──────────────┘     └─────────────┘     └──────────────┘
                                                                     │
                                                                     ▼
                                                              ┌──────────────┐
                                                              │  Admin       │
                                                              │  Approve     │
                                                              └──────┬───────┘
                                                                     │
                                                                     ▼
                                                              ┌──────────────┐
                                                              │  Akses App   │
                                                              │  Penuh       │
                                                              └──────────────┘
```

### Form Registrasi

1. **Username** — Nama pengguna unik dalam komunitas
2. **Email** — Untuk login
3. **Nomor Telepon** — Kontak utama
4. **Kode Undangan** — Kode unik komunitas (didapat dari admin/tetangga)
5. **Password** — Minimal 6 karakter

### Login

- **Email + Password** — Metode utama
- **Biometrik** — Face ID / Fingerprint (otomatis aktif setelah login pertama)

### Status Akun

| Status | Akses |
|--------|-------|
| `pending` | Tidak bisa akses fitur apapun, menunggu admin approve |
| `active` | Akses penuh sesuai role |
| `suspended` | Diblokir oleh admin, tidak bisa login |

---

## Sistem Role & Permission

### Role Default

| Role | Deskripsi | Bisa Apa |
|------|-----------|----------|
| **super_admin** | Pemilik/pengelola komunitas | Semua akses + kelola admin lain + kelola modul |
| **admin** | Pengurus (Ketua RT, Bendahara, dll) | Kelola warga, buat pengumuman, catat iuran, tanggapi laporan |
| **resident** | Warga biasa | Buat post, komentar, lihat pengumuman, lihat status iuran, jual barang, buat laporan |

### Perbedaan Akses per Role

| Fitur | Resident | Admin | Super Admin |
|-------|----------|-------|-------------|
| Buat postingan | ✅ | ✅ | ✅ |
| Komentar | ✅ | ✅ | ✅ |
| Hapus komentar orang lain | ❌ | ✅ | ✅ |
| Buat pengumuman | ❌ | ✅ | ✅ |
| Pin/hapus pengumuman | ❌ | ✅ | ✅ |
| Lihat status iuran sendiri | ✅ | ✅ | ✅ |
| Lihat matrix iuran semua warga | ❌ | ✅ | ✅ |
| Catat pembayaran | ❌ | ✅ | ✅ |
| Catat pengeluaran | ❌ | ✅ | ✅ |
| Jual barang di marketplace | ✅ | ✅ | ✅ |
| Buat laporan darurat | ✅ | ✅ | ✅ |
| Tanggapi/selesaikan laporan | ❌ | ✅ | ✅ |
| Approve/reject warga baru | ❌ | ✅ | ✅ |
| Kelola role warga | ❌ | ❌ | ✅ |
| Kelola tag komunitas | ❌ | ✅ | ✅ |
| Enable/disable modul | ❌ | ❌ | ✅ |

### Custom Role

Admin bisa membuat role kustom (misal "Bendahara", "Sekretaris", "Security") dengan permission set yang bisa dipilih:

- `create_post`, `create_comment`, `moderate_posts`
- `create_announcement`, `manage_announcement`
- `manage_iuran`, `record_payment`, `manage_expenditure`
- `manage_residents`, `manage_modules`
- `manage_reports` (laporan darurat)

---

## Fitur Lengkap

### 1. Papan Warga (Community Board)

Timeline diskusi komunitas — tempat warga berbagi info, bertanya, dan berdiskusi.

#### Workflow: Buat Postingan

```
Warga klik "+" ──▶ Pilih kategori/tag ──▶ Tulis konten ──▶ Tambah foto (opsional, max 3)
                                                                    │
                                                                    ▼
                                                          Upload ke Storage ──▶ Post muncul di timeline
```

#### Kemampuan

- **Buat post** — Teks + gambar (max 3, max 5MB per gambar)
- **Tag/kategori** — Setiap post wajib pilih tag (info, jual-beli, kehilangan, diskusi, keamanan, dll — dikonfigurasi per komunitas)
- **Timeline** — Infinite scroll, 20 post per halaman, urutan terbaru
- **Komentar** — Diskusi di bawah setiap post
- **Search** — Full-text search (mendukung bahasa Indonesia)
- **Filter tag** — Tampilkan post berdasarkan kategori tertentu
- **Like** — Apresiasi postingan warga lain
- **Hapus komentar** — Penulis post + admin bisa hapus komentar
- **Notifikasi** — Penulis post dapat notif saat ada komentar baru

#### Tampilan Post Card

```
┌─────────────────────────────────────┐
│ [Avatar] Ahmad · Blok A/12 · 3j    │
│                                     │
│ Ada yang kehilangan kucing oren?    │
│ Ditemukan di taman blok C...        │
│ [📷 Foto kucing]                    │
│                                     │
│ 🏷️ kehilangan     💬 4 komentar    │
└─────────────────────────────────────┘
```

---

### 2. Pengumuman Resmi

Pengumuman resmi dari pengurus komunitas ke seluruh warga.

#### Workflow: Buat Pengumuman (Admin Only)

```
Admin klik "Buat" ──▶ Isi judul + isi ──▶ Pilih prioritas ──▶ Tambah foto (opsional)
                                                │                        │
                                                ▼                        ▼
                                    ┌─────────────────────┐    Upload attachment
                                    │ Normal / Penting /  │
                                    │ Darurat             │
                                    └─────────┬───────────┘
                                              │
                                              ▼
                              Jika Penting/Darurat ──▶ Push notif ke semua warga
```

#### Kemampuan

- **Buat pengumuman** — Judul, isi, lampiran (foto), prioritas
- **3 level prioritas:**
  - `Normal` — Informasi biasa (border teal)
  - `Penting` — Perlu perhatian (border amber, push notif)
  - `Darurat` — Urgent (border merah, push notif bypass preference)
- **Pin** — Pengumuman penting selalu di atas
- **Read tracking** — Admin bisa lihat siapa yang sudah/belum baca
- **Statistik** — Persentase warga yang sudah membaca
- **Daftar belum baca** — Admin bisa lihat siapa yang belum buka

#### Tampilan

```
┌─ amber border ──────────────────────┐
│ 📌 PINNED · Penting                │
│ Pemadaman Listrik Besok             │
│ Akan ada pemadaman dari PLN...      │
│ Pak RT · 2 jam lalu · Dibaca 78%   │
└─────────────────────────────────────┘
```

---

### 3. Iuran (Keuangan)

Dashboard keuangan komunitas — transparansi penuh untuk pemasukan dan pengeluaran.

#### Workflow: Catat Pembayaran (Admin)

```
Admin buka Iuran ──▶ Tab "Status Bayar" ──▶ Pilih warga ──▶ Pilih kategori + periode
                                                                      │
                                                                      ▼
                                                            Input jumlah + bukti foto
                                                                      │
                                                                      ▼
                                                            Status warga berubah "Lunas"
```

#### Workflow: Catat Pengeluaran (Admin)

```
Admin buka Iuran ──▶ Tab "Pengeluaran" ──▶ Klik "Catat Pengeluaran"
                                                      │
                                                      ▼
                                            Pilih kategori pengeluaran
                                            Input jumlah + keterangan + bukti foto
                                                      │
                                                      ▼
                                            Saldo otomatis terupdate
```

#### Kemampuan

**Untuk Warga (Resident):**
- Lihat status bayar sendiri per kategori per bulan
- Lihat riwayat pembayaran pribadi
- Lihat ringkasan komunitas (total terkumpul vs target — tanpa detail per orang)

**Untuk Admin:**
- Kelola kategori iuran (nama, jumlah, frekuensi: bulanan/triwulan/tahunan/sekali)
- Catat pembayaran individual + bulk
- Upload bukti bayar (foto transfer)
- Lihat matrix pembayaran per unit (siapa sudah/belum bayar)
- Catat pengeluaran dengan kategori + bukti
- Lihat saldo (total masuk - total keluar)
- Kirim reminder ke warga yang belum bayar (push notif)
- Jumlah berbeda per tipe unit (misal: hook lebih mahal)

#### Pencegahan Duplikat

Sistem mencegah pencatatan ganda — kombinasi (warga + kategori + periode) harus unik.

---

### 4. Marketplace (Dagangan)

Jual-beli barang antar warga dalam komunitas.

#### Workflow: Jual Barang

```
Warga klik "+" ──▶ Isi nama barang + harga ──▶ Pilih kondisi + kategori
                                                        │
                                                        ▼
                                              Tambah foto (max 3) + nomor WA
                                                        │
                                                        ▼
                                              Barang muncul di marketplace
```

#### Workflow: Beli/Minat Barang

```
Warga browse marketplace ──▶ Klik item ──▶ Lihat detail + foto
                                                  │
                                                  ▼
                                        Klik "Hubungi via WhatsApp"
                                                  │
                                                  ▼
                                        Buka WhatsApp dengan pesan otomatis
```

#### Kemampuan

- **Listing** — Grid view dengan foto, harga, nama penjual
- **7 kategori:** Elektronik, Furniture, Pakaian, Mainan, Dapur, Otomotif, Lainnya
- **4 kondisi:** Baru, Seperti Baru, Bekas Bagus, Bekas
- **Filter** — Per kategori
- **Detail item** — Foto besar, deskripsi, kondisi, info penjual
- **Kontak WhatsApp** — Langsung buka WA ke penjual dengan pesan template
- **Kelola dagangan sendiri** — Ubah status (Tersedia → Dipesan → Terjual), hapus
- **Pull-to-refresh** — Update listing terbaru

#### Status Barang

| Status | Arti |
|--------|------|
| `tersedia` | Masih dijual |
| `dipesan` | Ada yang minat, sedang nego |
| `terjual` | Sudah laku |

---

### 5. Laporan Darurat

Sistem pelaporan kejadian darurat ke pengurus/security komunitas.

#### Workflow: Buat Laporan (Warga)

```
Warga klik "Lapor!" ──▶ Pilih jenis kejadian ──▶ Jelaskan kejadian
                                                        │
                                                        ▼
                                              Isi lokasi + foto bukti (max 3)
                                                        │
                                                        ▼
                                              Kirim ──▶ Notifikasi ke admin & security
```

#### Workflow: Tanggapi Laporan (Admin/Security)

```
Admin buka laporan ──▶ Klik "Tanggapi" ──▶ Tulis catatan tindakan + foto bukti
                                                        │
                                                        ▼
                                              Status: Dilaporkan → Diproses
                                                        │
                                                        ▼
                              Setelah selesai ──▶ Klik "Selesaikan" + catatan final
                                                        │
                                                        ▼
                                              Status: Diproses → Selesai
```

#### Kemampuan

- **6 kategori kejadian:**
  - 🔥 Kebakaran
  - 🔒 Pencurian
  - 🌊 Banjir
  - 🚗 Kecelakaan
  - 👁️ Mencurigakan
  - 📋 Lainnya
- **Foto bukti** — Max 3 foto per laporan
- **Lokasi** — Teks lokasi (auto-fill dari unit pelapor)
- **Status tracking** — Dilaporkan → Diproses → Selesai
- **Timeline view** — Detail page dengan progress timeline
- **Tanggapan admin** — Catatan + foto bukti tindakan
- **Notifikasi otomatis** — Push notif ke semua admin & security saat ada laporan baru
- **Warna status:**
  - Merah = Dilaporkan (belum ditangani)
  - Kuning = Diproses (sedang ditindaklanjuti)
  - Hijau = Selesai

---

### 6. Lainnya (Pengaturan & Admin)

Menu pengaturan profil dan tools administrasi.

#### Untuk Semua Warga

- **Profil** — Edit nama, foto, unit
- **Ganti password**
- **Preferensi notifikasi** — On/off per modul
- **Info komunitas** — Nama, kode undangan (copy to clipboard)
- **Bantuan** — Deskripsi fitur-fitur
- **Tentang** — Versi app
- **Logout**

#### Untuk Admin/Super Admin (Menu Tambahan)

- **Kelola Warga** — Approve/reject pending, suspend/activate, lihat semua warga
- **Kelola Role** — Assign/remove role, buat custom role dengan permission set
- **Kelola Tag** — Tambah/edit/hapus tag untuk Papan Warga

---

## Arsitektur Teknis

### Stack

| Layer | Teknologi |
|-------|-----------|
| Framework | Flutter 3.11+ / Dart |
| State Management | flutter_bloc (BLoC pattern) |
| Navigation | go_router (declarative routing) |
| Backend | Supabase (PostgreSQL + Auth + Storage + Realtime) |
| Local DB | drift (SQLite, untuk offline cache) |
| Push Notification | Firebase Cloud Messaging |
| Secure Storage | flutter_secure_storage |
| Biometric | local_auth |

### Pola Arsitektur

```
┌─────────────────────────────────────────────────┐
│                   UI Layer                        │
│  Pages → Widgets → Theme                         │
├─────────────────────────────────────────────────┤
│                 Logic Layer                       │
│  BLoC (Events → States)                          │
├─────────────────────────────────────────────────┤
│                 Data Layer                        │
│  Repository → Supabase Client                    │
├─────────────────────────────────────────────────┤
│              Core Platform                        │
│  Auth │ Events │ Storage │ Notifications │ Tenant │
└─────────────────────────────────────────────────┘
```

### Sistem Modul

Setiap fitur adalah `FeatureModule` yang independen:

```dart
abstract class FeatureModule {
  String get moduleId;        // ID unik
  String get displayName;     // Nama tampilan
  IconData get icon;          // Ikon navigasi
  String get routePath;       // Path routing

  Future<void> initialize(CoreServices services);
  Widget buildRoot(BuildContext context);
  Future<void> dispose();
}
```

Modul bisa di-enable/disable per tenant tanpa perubahan kode. Navigasi bottom bar otomatis menyesuaikan modul yang aktif.

### Offline Support

- Read: Konten ter-cache ditampilkan saat offline
- Write: Operasi di-queue dan di-sync saat koneksi kembali
- Connectivity monitoring otomatis

### Security

- Row-Level Security (RLS) di semua tabel — tenant isolation di level database
- Input sanitization sebelum storage
- Secure token storage (Keychain/Keystore)
- Biometric authentication

---

## Setup Development

### Prerequisites

- Flutter SDK 3.11+
- Dart SDK 3.11+
- Xcode (untuk iOS)
- Android Studio (untuk Android)
- Supabase CLI (untuk local development)

### Install & Run

```bash
# Clone & masuk ke folder
cd tetangga_app

# Install dependencies
flutter pub get

# Generate drift database code
dart run build_runner build

# Buat file environment
cp .env.example .env.local
# Edit .env.local:
#   SUPABASE_URL=https://your-project.supabase.co
#   SUPABASE_ANON_KEY=your-anon-key

# Run di emulator/device
flutter run
```

### iOS Setup

```bash
cd ios
pod install
cd ..
flutter run -d ios
```

### Struktur Folder

```
lib/
├── core/                    # Platform services (shared)
│   ├── auth/               # AuthService, AuthBloc, BiometricService
│   ├── config/             # Environment config
│   ├── events/             # EventBus, AppEvent definitions
│   ├── modules/            # FeatureModule interface, ModuleRegistry, CoreServices
│   ├── notifications/      # NotificationService, NotificationHelper
│   ├── offline/            # OfflineQueue, ConnectivityMonitor
│   ├── realtime/           # RealtimeService (Supabase subscriptions)
│   ├── security/           # InputSanitizer
│   ├── storage/            # StorageService, MediaPickerService
│   ├── tenant/             # TenantConfig, TerminologyResolver
│   └── widgets/            # ImageSourcePicker, UserAvatar, shared widgets
├── features/               # Feature modules (self-contained)
│   ├── papan_warga/
│   │   ├── bloc/           # TimelineBloc, CreatePostBloc, CommentBloc, SearchBloc, LikeBloc
│   │   ├── data/           # PostRepository, CommentRepository, TagConfigService
│   │   ├── domain/         # PostValidator
│   │   └── ui/             # TimelinePage, CreatePostPage, PostDetailPage, ImageViewerPage
│   ├── pengumuman/
│   │   ├── bloc/           # AnnouncementListBloc, CreateAnnouncementBloc, ReadTrackingBloc
│   │   ├── data/           # AnnouncementRepository, ReadReceiptRepository
│   │   └── ui/             # AnnouncementListPage, CreateAnnouncementPage, DetailPage
│   ├── iuran/
│   │   ├── bloc/           # CategoryBloc, PaymentBloc, ExpenditureBloc, BalanceBloc, ReminderBloc
│   │   ├── data/           # CategoryRepository, PaymentRepository, ExpenditureRepository
│   │   └── ui/             # IuranSimplePage (tabs: Status Bayar + Pengeluaran)
│   ├── marketplace/
│   │   └── marketplace_page.dart, my_items_page.dart (self-contained)
│   ├── laporan_darurat/
│   │   └── laporan_darurat_page.dart, laporan_detail_page.dart (self-contained)
│   ├── lainnya/
│   │   └── lainnya_module.dart, kelola_warga/role/tag pages
│   └── notifications/
│       └── notification_center_page.dart
├── shell/                  # App shell (navigation, theme, auth screens)
│   ├── auth/               # LoginPage, RegisterPage
│   ├── branding/           # TenantBrandingWidget
│   ├── navigation/         # AppRouter (GoRouter), AppShell (bottom nav)
│   ├── theme/              # AppTheme, AppColors
│   └── widgets/            # PatternBackground, shell-level widgets
├── app_initializer.dart    # Startup orchestration
├── app.dart                # Root widget, lifecycle management
└── main.dart               # Entry point
```

---

## Database & Migrations

Migrations ada di `supabase/migrations/` dan harus dijalankan berurutan:

| File | Isi |
|------|-----|
| `000001_core_platform.sql` | Tenants, profiles, roles, device tokens, event log |
| `000002_papan_warga.sql` | Posts, comments, likes, tags, full-text search |
| `000003_pengumuman.sql` | Announcements, read receipts |
| `000004_iuran.sql` | Categories, payments, expenditures, reminders |
| `000012_laporan_darurat.sql` | Emergency reports, status tracking |
| `000013_marketplace.sql` | Marketplace items |

Semua tabel menggunakan Row-Level Security (RLS) untuk isolasi data antar tenant.

```bash
# Apply migrations
supabase db push

# Atau untuk local development
supabase start
supabase db reset
```

---

## Kontak & Kontribusi

Project ini bersifat private. Untuk akses atau pertanyaan, hubungi maintainer.
