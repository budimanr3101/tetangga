---
inclusion: fileMatch
fileMatchPattern: "**/*.dart"
---

# Tetangga App — UI Design System

## Design Philosophy

- **Utility-first, not social-first.** Users open this app to get things done, not to scroll.
- **Clean, not empty.** Purposeful whitespace. Every pixel earns its place.
- **Familiar patterns.** Indonesian users know Gojek, Grab, WhatsApp. Leverage those mental models.
- **No AI slop.** No gratuitous gradients, no over-rounded everything, no generic illustrations.

## Color Palette

```dart
// Primary — Trust, community, growth
static const Color primary = Color(0xFF0D9488);       // Teal 600
static const Color primaryLight = Color(0xFF14B8A6);  // Teal 500
static const Color primaryDark = Color(0xFF0F766E);   // Teal 700
static const Color onPrimary = Color(0xFFFFFFFF);

// Secondary — Attention, warmth (announcements, alerts)
static const Color secondary = Color(0xFFF59E0B);     // Amber 500
static const Color secondaryLight = Color(0xFFFBBF24); // Amber 400
static const Color secondaryDark = Color(0xFFD97706);  // Amber 600

// Semantic
static const Color error = Color(0xFFEF4444);         // Red 500
static const Color success = Color(0xFF22C55E);       // Green 500
static const Color warning = Color(0xFFF59E0B);       // Amber 500
static const Color info = Color(0xFF3B82F6);          // Blue 500

// Surfaces
static const Color background = Color(0xFFF9FAFB);    // Gray 50
static const Color surface = Color(0xFFFFFFFF);       // White
static const Color surfaceVariant = Color(0xFFF3F4F6); // Gray 100

// Text
static const Color textPrimary = Color(0xFF111827);   // Gray 900
static const Color textSecondary = Color(0xFF6B7280); // Gray 500
static const Color textTertiary = Color(0xFF9CA3AF);  // Gray 400
static const Color textOnColor = Color(0xFFFFFFFF);

// Borders & Dividers
static const Color border = Color(0xFFE5E7EB);       // Gray 200
static const Color divider = Color(0xFFF3F4F6);      // Gray 100
```

## Typography

Use `Inter` font family (or system default if not bundled). Never use decorative fonts.

```dart
// Heading hierarchy
headlineLarge:  Inter 24px / Bold / Gray 900 / letterSpacing: -0.5
headlineMedium: Inter 20px / SemiBold / Gray 900 / letterSpacing: -0.3
headlineSmall:  Inter 18px / SemiBold / Gray 900

// Body
bodyLarge:  Inter 16px / Regular / Gray 900 / height: 1.5
bodyMedium: Inter 14px / Regular / Gray 700 / height: 1.5
bodySmall:  Inter 12px / Regular / Gray 500 / height: 1.4

// Labels & Captions
labelLarge:  Inter 14px / Medium / Gray 700
labelMedium: Inter 12px / Medium / Gray 500
labelSmall:  Inter 11px / Medium / Gray 400
```

## Spacing & Layout

- Base unit: **4px**
- Standard padding: **16px** (horizontal), **12px** (vertical between cards)
- Card padding: **16px** all sides
- Section spacing: **24px**
- Screen horizontal padding: **16px**
- Bottom nav height: **64px**
- Touch target minimum: **44x44px**

## Border Radius

- Cards: **12px**
- Buttons: **8px**
- Chips/Tags: **16px** (pill shape)
- Avatar: **full circle**
- Input fields: **8px**
- Bottom sheet: **16px** top corners

Do NOT use border-radius larger than 16px on cards. Avoid over-rounding.

## Elevation & Shadows

Use subtle shadows only. No heavy drop shadows.

```dart
// Card shadow (default)
BoxShadow(
  color: Color(0x0A000000), // 4% opacity black
  blurRadius: 8,
  offset: Offset(0, 2),
)

// Elevated card (active/pressed)
BoxShadow(
  color: Color(0x14000000), // 8% opacity black
  blurRadius: 16,
  offset: Offset(0, 4),
)
```

Prefer `border: Border.all(color: border)` over shadows for most cards in lists.

## Component Patterns

### Post Card
```
┌─────────────────────────────────┐
│ [Avatar] Name · Unit · 3h ago   │  ← Row: avatar(32px) + column(name, metadata)
│                                 │
│ Post content text here...       │  ← bodyLarge, max 4 lines then "Selengkapnya"
│ [Optional: image grid]          │  ← Max 3 images, aspect ratio 16:9
│                                 │
│ 🏷️ tag-name     💬 4 komentar  │  ← Row: chip(tag) + spacer + comment count
└─────────────────────────────────┘
```

### Announcement Card
```
┌─ amber left border (4px) ───────┐
│ 📌 PENGUMUMAN                   │  ← labelMedium, amber color, uppercase
│ Title of announcement           │  ← headlineSmall, bold
│ Preview text truncated...       │  ← bodyMedium, max 2 lines
│ 2 jam lalu · Ketua RT          │  ← labelSmall, gray
└─────────────────────────────────┘
```

Priority colors for left border:
- Normal: `primary` (teal)
- Important: `secondary` (amber)
- Urgent: `error` (red)

### Payment Status Card
```
┌─────────────────────────────────┐
│  ✓ Lunas          Mei 2025     │  ← Large icon (green check or red X)
│  Iuran Keamanan                 │
│  Rp 150.000                     │  ← headlineMedium, bold
└─────────────────────────────────┘
```

### Bottom Navigation
- Max 5 items (4 for MVP: Beranda, Pengumuman, Iuran, Lainnya)
- Active: filled icon + label + primary color
- Inactive: outline icon + label + gray
- No floating labels, no badges unless notification count > 0

### Buttons
- **Primary (FilledButton):** primary color background, white text, 8px radius, 48px height
- **Secondary (OutlinedButton):** white background, primary border, primary text
- **Text (TextButton):** no background, primary text, used for tertiary actions
- **Destructive:** error color background, white text (only for delete/remove actions)

### Input Fields
- OutlineInputBorder with 8px radius
- Border color: `border` (gray 200)
- Focus border: `primary` (teal)
- Error border: `error` (red)
- Label above field (not floating — clearer for non-tech users)
- Helper text below in `labelSmall`

### Empty States
- Centered icon (48px, gray 300)
- Title in `bodyLarge` bold
- Subtitle in `bodyMedium` gray
- Optional CTA button below
- NO illustrations. Keep it text + icon only.

### Loading States
- Use `CircularProgressIndicator` with primary color, strokeWidth 2
- For lists: show 3 shimmer placeholder cards (gray 100 animated)
- Never show blank white screen

## Animations & Transitions

- Page transitions: **300ms** slide or fade
- Button press: **100ms** scale down to 0.97
- Card appear: **200ms** fade in + slight slide up (8px)
- Tab switch: **200ms** crossfade
- No bouncing. No spring physics. Keep it crisp.

## Iconography

- Use Material Icons (filled variant for active, outlined for inactive)
- Icon size in nav: **24px**
- Icon size in cards: **20px**
- Icon size in buttons: **18px**
- Color follows text color rules (primary for active, gray for inactive)

## Dark Mode (Future)

Not in Phase 1. When implemented:
- Background: Gray 900 (#111827)
- Surface: Gray 800 (#1F2937)
- Text primary: White
- Text secondary: Gray 400
- Primary stays teal (works on dark)
- Cards: no shadow, use 1px border (gray 700)

## Anti-Patterns — NEVER Do These

1. ❌ Gradient backgrounds on screens or cards
2. ❌ Border radius > 16px on rectangular elements
3. ❌ Stock illustrations or generic vector art
4. ❌ More than 2 font weights on one screen
5. ❌ Floating action buttons for secondary actions
6. ❌ Snackbars that auto-dismiss important errors
7. ❌ Bottom sheets for simple confirmations (use dialogs)
8. ❌ Horizontal scrolling lists without clear affordance
9. ❌ Text smaller than 11px anywhere
10. ❌ Colors not from the defined palette

## Language & Copy

- All UI text in **Bahasa Indonesia** (natural, conversational)
- Button labels: short verbs ("Kirim", "Simpan", "Masuk", "Daftar")
- Error messages: specific and helpful ("Nomor telepon wajib diisi", not "Field required")
- Empty states: friendly ("Belum ada postingan. Jadi yang pertama!")
- Timestamps: relative ("3 jam lalu", "kemarin", "2 hari lalu")
- Numbers: Indonesian format (Rp 150.000, not Rp 150,000)
