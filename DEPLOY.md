# Deploy PawHaven: Vercel + Supabase

**Arsitektur**

```
Browser ──► Vercel (Next.js, halaman statis + JS)
   │
   └──────► Supabase
              ├─ Postgres   : profiles, pets, applications, conversations, messages, reports, …
              ├─ Auth       : daftar, login, verifikasi email (kode 6 digit), reset password
              ├─ Storage    : bucket `pet-photos` (foto listing)
              └─ Realtime   : pesan & lamaran baru langsung muncul tanpa refresh
```

Browser bicara langsung ke Supabase memakai **anon key**. Kunci ini memang boleh publik:
yang melindungi data adalah **Row Level Security** di `supabase/migrations/…_init.sql`
(misal: orang lain tidak bisa membaca chat Anda, pemilik tidak bisa menyetujui listingnya sendiri,
user biasa tidak bisa menjadikan dirinya admin).

Tanpa env var Supabase, aplikasi otomatis jalan di **mode demo** (localStorage) seperti sebelumnya.

---

## 1. Buat project Supabase

1. Daftar/masuk di https://supabase.com → **New project**.
   Region: **Southeast Asia (Singapore)** kalau penggunanya di Indonesia. Simpan password database.
2. Buka **SQL Editor** → **New query** → salin seluruh isi
   `supabase/migrations/20261202000000_init.sql` → **Run**. Harus "Success. No rows returned".
   Ulangi untuk `supabase/migrations/20261203000000_workflow_guards.sql` (query baru, lalu **Run**).
3. **Project Settings → API** (atau *Data API*): catat
   - **Project URL** → `NEXT_PUBLIC_SUPABASE_URL`
   - **anon / publishable key** → `NEXT_PUBLIC_SUPABASE_ANON_KEY`
   - **service_role / secret key** → hanya untuk `npm run seed` di laptop Anda. **Jangan pernah** taruh di Vercel atau commit.

## 2. Atur Auth di Supabase

**Authentication → Sign In / Providers → Email**: pastikan *Confirm email* **aktif**.

**Authentication → Email Templates → Confirm signup**: halaman `/verify-email` meminta kode 6 digit,
jadi tambahkan `{{ .Token }}` ke template, contoh:

```html
<h2>Verifikasi email PawHaven</h2>
<p>Kode verifikasi Anda: <strong>{{ .Token }}</strong></p>
<p>Atau klik: <a href="{{ .ConfirmationURL }}">verifikasi email</a></p>
```

Template **Reset password** biarkan default (memakai link `{{ .ConfirmationURL }}`).

**Authentication → URL Configuration** (isi setelah dapat domain Vercel di langkah 4):
- *Site URL*: `https://NAMA-APP.vercel.app` (atau domain Anda sendiri)
- *Redirect URLs*: `https://NAMA-APP.vercel.app/**` dan `http://localhost:3000/**`

**Email sungguhan (wajib untuk produksi):** SMTP bawaan Supabase hanya untuk uji coba — dibatasi
beberapa email per jam dan hanya terkirim ke anggota tim project. Untuk pengguna sungguhan,
atur **Project Settings → Authentication → SMTP Settings** dengan penyedia seperti Resend, Brevo,
Mailgun, atau SendGrid.

## 3. Coba di laptop

```bash
cp .env.example .env.local
```

Isi `NEXT_PUBLIC_SUPABASE_URL` dan `NEXT_PUBLIC_SUPABASE_ANON_KEY` di `.env.local`, lalu:

```bash
npm install
```

```bash
npm run dev
```

Buka http://localhost:3000, daftar akun baru, cek email untuk kodenya.

**Opsional — isi data demo** (14 hewan, 7 akun termasuk admin). Isi juga `SUPABASE_SERVICE_ROLE_KEY`
di `.env.local`, lalu:

```bash
npm run seed
```

> ⚠️ Akun demo memakai password publik `pawhaven123`. Pakai seed hanya untuk staging/demo,
> atau hapus akun-akun itu (Authentication → Users) sebelum aplikasi dibuka untuk umum.

## 4. Deploy ke Vercel

1. Commit & push perubahan ini ke GitHub.
   > Vercel GitHub App harus terpasang di akun **pemilik** repo. Collaborator tidak bisa
   > memasangnya di repo orang lain, jadi production dideploy dari fork **`bspuluh/pawhaven`**.
   > Setelah ada perubahan di `dero-10/pawhaven`, klik **Sync fork** di GitHub (atau push ke
   > kedua remote) supaya Vercel ikut deploy ulang.
2. https://vercel.com → **Add New → Project** → import repo `pawhaven`.
   Framework otomatis terdeteksi **Next.js**; build command & output biarkan default.
3. **Environment Variables** (untuk Production, Preview, dan Development):

   | Nama | Nilai |
   |---|---|
   | `NEXT_PUBLIC_SUPABASE_URL` | Project URL dari Supabase |
   | `NEXT_PUBLIC_SUPABASE_ANON_KEY` | anon / publishable key |

   (Alternatif: pasang integrasi **Supabase** dari Vercel Marketplace, env var terisi otomatis.)
4. **Deploy**. Setelah dapat domain `*.vercel.app`, kembali ke langkah 2 → *URL Configuration*.

Setiap `git push` ke branch utama akan otomatis deploy ulang. Env var `NEXT_PUBLIC_*` ditanam saat
build, jadi kalau Anda mengubahnya di Vercel, lakukan **Redeploy**.

## 5. Jadikan akun Anda admin (workspace Moderasi)

Daftar lewat website dulu, lalu di **SQL Editor**:

```sql
update public.profiles set role = 'admin'
where id = (select id from auth.users where email = 'email-anda@contoh.com');
```

Listing baru berstatus *pending review* dan baru tampil publik setelah admin menyetujuinya di
`/admin/moderation`.

## Checklist uji setelah deploy

- [ ] Daftar akun → email berisi kode → verifikasi → masuk
- [ ] Logout / login lagi; *Forgot password* → link di email → set password baru
- [ ] Post a pet dengan foto → muncul di **Storage → pet-photos** dan tabel `pets` (status `pending_review`)
- [ ] Login admin → setujui listing → tampil di `/pets`
- [ ] Akun lain: simpan hewan, ajukan adopsi, kirim pesan → pemilik melihatnya tanpa refresh
- [ ] Laporkan listing → muncul di tab Reports admin

## Batasan yang perlu diketahui

- Aplikasi memuat semua data yang boleh dilihat user sekaligus saat dibuka (cocok untuk ratusan
  listing). Kalau listing mencapai ribuan, ganti `fetchAll` di `src/lib/remote.ts` dengan query
  per halaman (filter + paginasi di server). Supabase juga membatasi 1.000 baris per query secara default.
- Draft "Post a pet" dan draft formulir adopsi disimpan di perangkat (localStorage), bukan di database.
- `distanceMiles` untuk listing baru selalu 0 (belum ada geolokasi).
- Mengganti email di halaman Account mengirim link konfirmasi ke alamat baru; email baru berlaku
  setelah link diklik.

## File yang terlibat

| File | Isi |
|---|---|
| `supabase/migrations/20261202000000_init.sql` | Tabel, RLS, trigger, RPC, bucket foto, realtime |
| `supabase/migrations/20261203000000_workflow_guards.sql` | Penjaga alur: review listing, satu adopter per hewan, blokir dua arah |
| `src/lib/supabase.ts` | Client Supabase (null kalau env kosong → mode demo) |
| `src/lib/remote.ts` | Pemetaan baris database ⇄ tipe aplikasi, upload foto |
| `src/lib/store.tsx` | API `useStore()` yang sama untuk semua halaman, dua backend |
| `scripts/seed-supabase.ts` | Isi data demo ke Supabase (`npm run seed`) |
| `.env.example` | Daftar env var |
