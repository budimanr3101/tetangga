# RBAC — Role-Based Access Control

## Tetangga App Permission System

Dokumen ini mendefinisikan role, permission, dan akses kontrol di Tetangga App.

---

## Daftar Role

| Role | Deskripsi | Contoh User |
|------|-----------|-------------|
| **super_admin** | Pemilik/pengelola tertinggi komunitas. Full akses semua fitur + kelola role + kelola modul. | Developer, pemilik cluster |
| **admin** | Pengurus harian komunitas. Kelola warga, keuangan, pengumuman, laporan. | Ketua RT, Bendahara, Sekretaris |
| **security** | Petugas keamanan. Bisa tanggapi laporan darurat. | Satpam, petugas jaga |
| **resident** | Warga biasa. Akses fitur komunitas standar. | Semua penghuni |

---

## Permission Matrix

### Papan Warga (Community Board)

| Aksi | resident | security | admin | super_admin |
|------|:--------:|:--------:|:-----:|:-----------:|
| Lihat timeline | ✅ | ✅ | ✅ | ✅ |
| Buat postingan | ✅ | ✅ | ✅ | ✅ |
| Komentar | ✅ | ✅ | ✅ | ✅ |
| Like postingan | ✅ | ✅ | ✅ | ✅ |
| Search postingan | ✅ | ✅ | ✅ | ✅ |
| Hapus postingan sendiri | ✅ | ✅ | ✅ | ✅ |
| Hapus komentar sendiri | ✅ | ✅ | ✅ | ✅ |
| Hapus postingan orang lain | ❌ | ❌ | ❌ | ❌ |
| Hapus komentar orang lain | ❌ | ❌ | ❌ | ❌ |

> **Prinsip:** Setiap user bertanggung jawab atas kontennya sendiri. Tidak ada role yang bisa menghapus postingan atau komentar milik orang lain.

---

### Pengumuman Resmi

| Aksi | resident | security | admin | super_admin |
|------|:--------:|:--------:|:-----:|:-----------:|
| Lihat pengumuman | ✅ | ✅ | ✅ | ✅ |
| Buat pengumuman | ❌ | ❌ | ✅ | ✅ |
| Edit pengumuman | ❌ | ❌ | ✅ | ✅ |
| Pin/unpin pengumuman | ❌ | ❌ | ✅ | ✅ |
| Hapus pengumuman | ❌ | ❌ | ✅ | ✅ |
| Lihat statistik baca | ❌ | ❌ | ✅ | ✅ |
| Lihat daftar belum baca | ❌ | ❌ | ✅ | ✅ |

---

### Iuran (Keuangan)

| Aksi | resident | security | admin | super_admin |
|------|:--------:|:--------:|:-----:|:-----------:|
| Lihat status bayar sendiri | ✅ | ✅ | ✅ | ✅ |
| Bayar online (Midtrans) | ✅ | ✅ | ✅ | ✅ |
| Lihat ringkasan komunitas (agregat) | ✅ | ✅ | ✅ | ✅ |
| Lihat riwayat pembayaran sendiri | ✅ | ✅ | ✅ | ✅ |
| Lihat matrix per-unit (detail semua warga) | ❌ | ❌ | ✅ | ✅ |
| Catat pembayaran manual | ❌ | ❌ | ✅ | ✅ |
| Catat pembayaran bulk | ❌ | ❌ | ✅ | ✅ |
| Kelola kategori iuran (CRUD) | ❌ | ❌ | ✅ | ✅ |
| Catat pengeluaran | ❌ | ❌ | ✅ | ✅ |
| Kelola kategori pengeluaran | ❌ | ❌ | ✅ | ✅ |
| Kirim reminder pembayaran | ❌ | ❌ | ✅ | ✅ |
| Lihat saldo (pemasukan - pengeluaran) | ❌ | ❌ | ✅ | ✅ |

---

### Marketplace (Dagangan)

| Aksi | resident | security | admin | super_admin |
|------|:--------:|:--------:|:-----:|:-----------:|
| Lihat semua listing | ✅ | ✅ | ✅ | ✅ |
| Jual barang (buat listing) | ✅ | ✅ | ✅ | ✅ |
| Edit dagangan sendiri | ✅ | ✅ | ✅ | ✅ |
| Hapus dagangan sendiri | ✅ | ✅ | ✅ | ✅ |
| Ubah status dagangan sendiri | ✅ | ✅ | ✅ | ✅ |
| Hubungi penjual (WhatsApp) | ✅ | ✅ | ✅ | ✅ |
| Hapus dagangan orang lain | ❌ | ❌ | ❌ | ❌ |

> **Prinsip:** Dagangan adalah tanggung jawab penjual. Tidak ada role yang bisa menghapus atau mengedit dagangan milik orang lain.

---

### Laporan Darurat

| Aksi | resident | security | admin | super_admin |
|------|:--------:|:--------:|:-----:|:-----------:|
| Lihat semua laporan | ✅ | ✅ | ✅ | ✅ |
| Buat laporan baru | ✅ | ✅ | ✅ | ✅ |
| Lihat detail laporan | ✅ | ✅ | ✅ | ✅ |
| Tanggapi laporan (status → diproses) | ❌ | ✅ | ✅ | ✅ |
| Selesaikan laporan (status → selesai) | ❌ | ✅ | ✅ | ✅ |
| Terima notifikasi laporan baru | ❌ | ✅ | ✅ | ✅ |

---

### Administrasi & Pengaturan

| Aksi | resident | security | admin | super_admin |
|------|:--------:|:--------:|:-----:|:-----------:|
| Edit profil sendiri | ✅ | ✅ | ✅ | ✅ |
| Ganti password | ✅ | ✅ | ✅ | ✅ |
| Setting biometrik | ✅ | ✅ | ✅ | ✅ |
| Setting notifikasi | ✅ | ✅ | ✅ | ✅ |
| Lihat info komunitas | ✅ | ✅ | ✅ | ✅ |
| Copy kode undangan | ✅ | ✅ | ✅ | ✅ |
| Logout | ✅ | ✅ | ✅ | ✅ |
| Lihat menu admin | ❌ | ❌ | ✅ | ✅ |
| Approve/reject warga baru | ❌ | ❌ | ✅ | ✅ |
| Suspend/activate warga | ❌ | ❌ | ✅ | ✅ |
| Kelola tag komunitas | ❌ | ❌ | ✅ | ✅ |
| Assign/remove role warga | ❌ | ❌ | ❌ | ✅ |
| Enable/disable modul fitur | ❌ | ❌ | ❌ | ✅ |

---

### Admin Panel (Web)

| Aksi | resident | security | admin | super_admin |
|------|:--------:|:--------:|:-----:|:-----------:|
| Login ke admin panel | ❌ | ❌ | ✅ | ✅ |
| Dashboard statistik | ❌ | ❌ | ✅ | ✅ |
| Kelola warga | ❌ | ❌ | ✅ | ✅ |
| Kelola pengumuman | ❌ | ❌ | ✅ | ✅ |
| Kelola iuran | ❌ | ❌ | ✅ | ✅ |
| Kelola modul | ❌ | ❌ | ❌ | ✅ |
| Akses menu Platform (multi-tenant) | ❌ | ❌ | ❌ | ✅ |

---

## Permission IDs

Daftar permission yang bisa di-assign ke custom role:

| Permission ID | Deskripsi | Default Role |
|---------------|-----------|--------------|
| `create_post` | Buat postingan di Papan Warga | resident, security, admin, super_admin |
| `create_comment` | Komentar di postingan | resident, security, admin, super_admin |
| `delete_own_content` | Hapus postingan/komentar milik sendiri | resident, security, admin, super_admin |
| `create_announcement` | Buat pengumuman resmi | admin, super_admin |
| `manage_announcement` | Pin, edit, hapus pengumuman | admin, super_admin |
| `view_announcements` | Lihat pengumuman | resident, security, admin, super_admin |
| `manage_iuran` | Kelola kategori iuran | admin, super_admin |
| `record_payment` | Catat pembayaran warga | admin, super_admin |
| `manage_expenditure` | Catat dan kelola pengeluaran | admin, super_admin |
| `manage_residents` | Approve, reject, suspend warga | admin, super_admin |
| `manage_roles` | Assign dan remove role | super_admin |
| `manage_modules` | Enable/disable modul fitur | super_admin |
| `manage_reports` | Tanggapi dan selesaikan laporan darurat | security, admin, super_admin |
| `manage_tags` | Kelola tag komunitas | admin, super_admin |

---

## Enforcement Layer

RBAC di-enforce di 3 level:

### 1. Database (RLS — Row Level Security)
- Setiap tabel punya policy yang cek `tenant_id` dan role
- Data antar tenant 100% terisolasi
- Admin hanya bisa akses data tenant sendiri

### 2. Backend (Edge Functions)
- Webhook dan API cek role sebelum proses
- Service role key hanya dipakai server-side

### 3. Frontend (Flutter App)
- UI element di-hide/show berdasarkan role
- `AuthContext.hasRole()` dan `AuthContext.hasPermission()` dicek sebelum tampilkan aksi
- Menu admin hanya muncul untuk admin/super_admin
- Tombol "Tanggapi Laporan" hanya muncul untuk security/admin/super_admin

---

## Custom Role

Super admin bisa membuat role kustom via menu **Kelola Role**:

1. Buat role baru (misal: "Bendahara")
2. Pilih permission dari daftar di atas
3. Assign role ke warga

Custom role bisa punya kombinasi permission apapun. Contoh:
- **Bendahara**: `manage_iuran` + `record_payment` + `manage_expenditure`
- **Humas**: `create_announcement` + `manage_announcement`
- **Koordinator Keamanan**: `manage_reports` + `create_announcement`

---

## Hierarki Role

```
super_admin (semua akses)
    └── admin (kelola komunitas, tanpa kelola role/modul)
        └── security (tanggapi laporan darurat)
            └── resident (akses fitur dasar)
```

Role yang lebih tinggi otomatis punya semua permission role di bawahnya.

---

## Status Akun

| Status | Bisa Login | Bisa Akses Fitur |
|--------|:----------:|:----------------:|
| `pending` | ❌ | ❌ |
| `active` | ✅ | ✅ (sesuai role) |
| `suspended` | ❌ | ❌ |

- `pending` → menunggu admin approve
- `active` → akses penuh sesuai role
- `suspended` → diblokir oleh admin, tidak bisa login
