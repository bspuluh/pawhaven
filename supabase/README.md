# PawHaven — Database (Supabase / PostgreSQL)

| File | Isi |
|---|---|
| `migrations/20261202000000_init.sql` | Skema lengkap: 10 tabel, Row Level Security, trigger, fungsi RPC, bucket foto `pet-photos`, realtime |
| `migrations/20261203000000_workflow_guards.sql` | Penjaga alur kerja: review listing tidak bisa dilewati, edit listing yang sudah disetujui kembali ke review, lamaran hanya ke hewan aktif, satu adopter per hewan, blokir dua arah |
| `seed.sql` | Data contoh: 7 akun (1 admin, 2 shelter), 14 listing hewan, 5 lamaran adopsi, 3 percakapan / 7 pesan, 3 laporan, hewan tersimpan |

## Cara menjalankan

Di Supabase **SQL Editor** (atau `psql`), jalankan berurutan:

1. `migrations/20261202000000_init.sql`
2. `migrations/20261203000000_workflow_guards.sql`
3. `seed.sql` (opsional; aman dijalankan ulang, tidak membuat data ganda)

Dengan Supabase CLI: `supabase db reset` menjalankan semuanya otomatis.

Semua akun contoh memakai password `pawhaven123`, misalnya `demo@pawhaven.app` (user) dan
`admin@pawhaven.app` (moderator). Jangan jalankan `seed.sql` di database produksi yang terbuka untuk umum.

## Tabel

| Tabel | Fungsi |
|---|---|
| `profiles` | Data publik user (nama, kota, role, tipe akun), 1:1 dengan `auth.users` |
| `profile_private` | Email, telepon, preferensi — hanya pemilik & admin |
| `pets` | Listing hewan; status `pending_review` → `active` / `paused` / `adopted` / `rejected` |
| `applications` | Lamaran adopsi; maksimal 1 lamaran aktif per orang per hewan |
| `conversations`, `messages` | Chat antara calon adopter dan pemilik listing |
| `saved_pets`, `blocks` | Hewan favorit dan user yang diblokir |
| `reports`, `support_tickets` | Laporan pelanggaran (antrian moderasi) dan pesan ke support |

## Aturan keamanan utama (RLS + trigger)

- Pemilik listing tidak bisa menyetujui listingnya sendiri; listing baru harus di-review admin.
  Pemilik hanya bisa *active ↔ paused* dan menandai *adopted* untuk listing yang sudah disetujui.
- Mengubah isi listing yang sudah disetujui otomatis mengembalikannya ke `pending_review`.
- User tidak bisa mengubah `role` dirinya (hak `update` hanya untuk kolom `name`, `city`, `bio`).
- Chat hanya bisa dibaca peserta percakapan (dan admin). Blokir berlaku dua arah: kedua pihak tidak bisa
  saling mengirim pesan atau membuka percakapan baru.
- Lamaran hanya bisa dikirim ke hewan berstatus `active`.
- Pelamar hanya bisa menarik (withdraw) lamarannya. Menyetujui satu lamaran otomatis menandai hewan `adopted`
  dan menolak lamaran lain yang masih terbuka; satu hewan hanya bisa punya satu adopter yang disetujui.
- Jumlah `views` hanya bertambah lewat RPC `increment_pet_views`, tidak bisa diisi manual.
