# Onboarding Flow V2 — Admin-First Registration

## Prinsip Utama

- **Admin sebagai gatekeeper** — Admin RT yang input data warga, bukan warga self-register
- **No HP sebagai identifier** — Warga login pakai No HP + Password, tanpa email
- **Tanpa verifikasi email** — Trust sosial (admin kenal warganya)
- **Orang tua friendly** — Minimal step, minimal field

---

## Flow Overview

```
┌─────────────────────────────────────────────────────────────┐
│  PLATFORM ADMIN (Developer)                                  │
│  Buat tenant baru via Admin Panel                            │
│  → Nama komunitas, tipe, alamat                              │
│  → Input admin pertama (email + password)                    │
└──────────────────────────┬──────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│  ADMIN RT (Ketua RT / Pengurus)                              │
│  Login ke Admin Panel atau Mobile App                        │
│  → Input data warga (manual atau bulk Excel)                 │
│  → Setiap warga: nama, no rumah, no HP, role                 │
│  → System create "pre-registered" profile                    │
└──────────────────────────┬──────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│  WARGA (di Mobile App)                                       │
│  1. Download app                                             │
│  2. Masukkan No HP                                           │
│  3. System cek: No HP ada di database?                       │
│     ├─ Ada & belum set password → Set Password baru          │
│     ├─ Ada & sudah set password → Login biasa                │
│     └─ Tidak ada → "Hubungi admin RT Anda"                  │
│  4. Masuk ke app                                             │
└─────────────────────────────────────────────────────────────┘
```

---

## Detail per Aktor

### 1. Platform Admin (Developer)

**Di mana:** Admin Panel Web (`/platform/tenants/new`)

**Flow:**
1. Buat tenant baru (nama, tipe komunitas, alamat)
2. Input admin pertama:
   - Nama
   - Email (untuk login admin panel)
   - No HP
3. System create:
   - Tenant record
   - Auth user (email + default password)
   - Profile (tenant_id, display_name, phone, status: active)
   - Role assignment (super_admin)
   - Default tags, role definitions

**Teknis:**
- Create user via Edge Function `create-user` (service_role key)
- Tidak pakai client-side `signUp` (karena akan mengganti session aktif)

---

### 2. Admin RT (Ketua RT / Pengurus)

**Di mana:** Admin Panel Web atau Mobile App (menu Lainnya → Kelola Warga)

**Flow Input Warga Manual (1 per 1):**
1. Klik "Tambah Warga"
2. Isi form:
   - Nama lengkap (required)
   - No Rumah / Unit (required) — bisa duplikat (1 rumah bisa 2+ orang)
   - No HP (required, unique per tenant)
   - Role: Warga / Pengurus / Security
3. Klik "Simpan"
4. System create:
   - Profile record (status: active, has_claimed: false)
   - **BELUM** create auth user (dibuat saat warga first login)

**Flow Bulk Import (Excel/CSV):**
1. Download template CSV
2. Isi data: nama, no_rumah, no_hp, role
3. Upload file
4. System validate:
   - No HP unique per tenant
   - Format no HP valid (08xx atau +628xx)
   - Nama tidak kosong
5. Preview: X warga akan ditambahkan, Y error
6. Konfirmasi → batch insert profiles

**Teknis:**
- Profile dibuat dengan `has_claimed = false`
- Auth user BELUM dibuat (hemat resource)
- Auth user dibuat on-demand saat warga first login

---

### 3. Warga (di Mobile App)

**Di mana:** Mobile App — Login Screen

**Login Screen UI:**
```
┌─────────────────────────────┐
│         [Logo]              │
│      Tetangga App           │
│                             │
│  No HP                      │
│  ┌─────────────────────┐   │
│  │ 08123456789          │   │
│  └─────────────────────┘   │
│                             │
│  Password                   │
│  ┌─────────────────────┐   │
│  │ ••••••              │   │
│  └─────────────────────┘   │
│                             │
│  ┌─────────────────────┐   │
│  │      Masuk           │   │
│  └─────────────────────┘   │
│                             │
│  Belum punya akun?          │
│  Hubungi admin RT Anda      │
└─────────────────────────────┘
```

**Flow First Login (belum pernah set password):**
1. Warga masukkan No HP
2. System cek profile exists dengan `has_claimed = false`
3. Tampilkan "Set Password" screen:
   ```
   ┌─────────────────────────────┐
   │  Selamat datang, [Nama]!    │
   │  Unit: [No Rumah]           │
   │                             │
   │  Buat password untuk login  │
   │                             │
   │  Password Baru              │
   │  ┌─────────────────────┐   │
   │  │ ••••••              │   │
   │  └─────────────────────┘   │
   │                             │
   │  Konfirmasi Password        │
   │  ┌─────────────────────┐   │
   │  │ ••••••              │   │
   │  └─────────────────────┘   │
   │                             │
   │  ┌─────────────────────┐   │
   │  │   Aktifkan Akun      │   │
   │  └─────────────────────┘   │
   └─────────────────────────────┘
   ```
4. System:
   - Create auth user: `signUp(email: "08xxx@tetangga.app", password: ...)`
   - Update profile: `has_claimed = true`
   - Link auth user ID ke profile
5. Auto-login → masuk ke app

**Flow Login Biasa (sudah pernah set password):**
1. Masukkan No HP + Password
2. System: `signIn(email: "08xxx@tetangga.app", password: ...)`
3. Masuk ke app

**Flow No HP Tidak Terdaftar:**
1. Masukkan No HP
2. System cek → tidak ada profile
3. Tampilkan: "No HP belum terdaftar. Hubungi admin RT Anda untuk didaftarkan."

---

## Database Schema Changes

### Profiles table — tambah field:

```sql
ALTER TABLE profiles ADD COLUMN has_claimed BOOLEAN NOT NULL DEFAULT false;
```

- `has_claimed = false` → Admin sudah input, warga belum set password
- `has_claimed = true` → Warga sudah set password dan bisa login

### Auth user creation:

- **Admin:** Created saat platform admin buat tenant (via Edge Function)
- **Warga:** Created on-demand saat first login (via app)

---

## Edge Function: `create-user`

Dipakai oleh platform admin untuk create admin user tanpa mengganggu session aktif.

```
POST /create-user
Body: {
  email: "admin@email.com",
  password: "tetangga123",
  tenant_id: "uuid",
  display_name: "Pak RT",
  phone: "08123456789",
  unit_label: "Admin",
  role: "super_admin"
}

Response: { user_id: "uuid", success: true }
```

Menggunakan `supabase.auth.admin.createUser()` (service_role).

---

## Lupa Password

**Opsi 1 (Primary): Admin Reset**
- Warga hubungi admin RT
- Admin buka Kelola Warga → pilih warga → "Reset Password"
- System set temporary password atau delete auth user (warga harus set ulang)

**Opsi 2 (Future): OTP SMS**
- Warga klik "Lupa Password"
- System kirim OTP ke No HP via SMS/WhatsApp
- Warga masukkan OTP → set password baru
- Butuh: Twilio / WA Business API (ada cost per SMS)

---

## No HP Ganti

- Admin buka Kelola Warga → pilih warga → "Ubah No HP"
- System update:
  - Profile: phone field
  - Auth user: email field (dari `08lama@tetangga.app` ke `08baru@tetangga.app`)
- Warga login dengan No HP baru

---

## Keamanan

| Aspek | Implementasi |
|-------|-------------|
| No HP unique per tenant | Database unique constraint |
| Password minimal | 6 karakter (PIN-style OK) |
| Email verification | DISABLED (tidak perlu) |
| Session lifetime | 30+ hari (refresh token long-lived) |
| Brute force protection | Supabase built-in rate limiting |
| Admin trust | Admin kenal warganya secara sosial |

---

## Migration Plan (dari flow lama ke flow baru)

1. **Keep flow lama** sebagai fallback (self-register + invite code)
2. **Add flow baru** sebagai primary (admin pre-register)
3. Mobile app login screen:
   - Primary: "No HP + Password"
   - Secondary link: "Daftar sendiri" (flow lama, untuk edge case)
4. Admin panel:
   - Tambah "Input Warga" di halaman Kelola Warga
   - Tambah "Bulk Import" (CSV upload)

---

## Implementation Order

1. **Edge Function `create-user`** — untuk platform admin create admin users
2. **Database: add `has_claimed` field** — track warga yang belum claim
3. **Admin Panel: "Input Warga" form** — admin tambah warga manual
4. **Mobile App: Login flow update** — No HP first, detect unclaimed → set password
5. **Admin Panel: Bulk Import** — CSV upload
6. **Admin Panel: Reset Password** — admin reset password warga
7. **Admin Panel: Ubah No HP** — admin update no HP warga
