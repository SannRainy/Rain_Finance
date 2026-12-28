# Plan.md — RainFinance 8-Week MVP Execution Plan

Rencana kerja paruh waktu **6–8 minggu** (~10–15 jam/minggu) untuk membangun **RainFinance** dari nol hingga *production-ready*, live di internet, lengkap dengan CI/CD, test suite kuat, dan README portofolio Bahasa Inggris yang meyakinkan recruiter lokal maupun internasional.

---

## 1. Scope & Batasan Proyek

### In-Scope (MVP Portofolio)
- Authentication (Rails 8 built-in) + Multi-tenancy (`Account`, `Membership`, role `owner`/`finance`/`staff`).
- Audit log untuk aksi penting.
- CRUD Client & Invoice (line items, diskon, pajak, PDF via Solid Queue).
- Integrasi **satu** payment gateway sandbox dulu (**Midtrans**) dengan adapter pattern & webhook idempotent.
- Dashboard real-time dengan Hotwire (Turbo Streams + Solid Cable).
- Satu fitur AI terfokus: **upload PO/pesanan klien -> ekstraksi JSON -> konfirmasi user -> draf invoice**.
- Pengingat jatuh tempo via Solid Queue.
- Automated test (RSpec), GitHub Actions CI, Kamal 2 live deployment, dan README Bahasa Inggris.

### Fase 2 (setelah MVP live)
- Subscription / recurring invoice.
- REST API v1, API token, dan dokumentasi OpenAPI.

> Estimasi 8 minggu belum teruji. Jika meleset, geser jadwal atau pangkas fitur; jangan pangkas test pembayaran dan isolasi tenant.

### Out-of-Scope (Hindari Scope Creep)
- Full double-entry accounting / laporan neraca & laba rugi lengkap.
- Multi-currency FX conversion real-time.
- Mobile app native.
- Chatbot AI umum.
- Integrasi 2+ payment gateway sekaligus (cukup 1 yang solid & teruji, arsitektur sudah siap jika ingin ditambah).

---

## 2. Ringkasan Timeline (8 Minggu)

| Minggu | Fase | Milestone Utama |
|---|---|---|
| **Week 1** | Foundation & Deploy Awal | Rails 8 setup, Auth, Multi-tenancy, CI GitHub Actions, **Live Deploy pertama via Kamal** |
| **Week 2** | RBAC, Audit & Clients | Pundit policies, Audit Log, Switch Account, CRUD Clients |
| **Week 3** | Core Invoicing & PDF | Invoice & Line Items, Kalkulasi Pajak/Diskon, State Machine, PDF via Solid Queue |
| **Week 4** | Payments & Webhooks | Midtrans Sandbox, Payment Attempts, **Idempotent Webhook + Test** |
| **Week 5** | Overdue & Reminders | Automated Overdue & Reminder Mailers, buffer pembayaran |
| **Week 6** | Real-Time Dashboard & Perf | Hotwire KPI Dashboard, Live Turbo Streams, Query Optimization Benchmark |
| **Week 7** | AI Feature | AI Order-to-Draft Flow |
| **Week 8** | Hardening & Launch | Demo Seed Data, Security Audit, Polish English README, Walkthrough Video/GIF |

> [!TIP]
> Jika punya waktu lebih (full-time atau akhir pekan panjang), beberapa minggu bisa digabung sehingga selesai dalam **5–6 minggu**.

---

## 3. Rincian Tugas Per Minggu

### Week 1 — Foundation, Auth, Multi-Tenancy & First Deploy
**Goal:** Fondasi repo bersih, autentikasi & tenant isolation berjalan, dan aplikasi sudah **live** sejak minggu pertama.
- [ ] Generate aplikasi Rails 8 (`rails new rain_finance -d postgresql --css tailwind`).
- [ ] Setup RSpec, FactoryBot, Faker, Shoulda Matchers, RuboCop, Brakeman, Bundler Audit.
- [ ] Setup Rails 8 Authentication (`User`, session).
- [ ] Buat model `Account`, `Membership`, dan `Current` (`Current.user`, `Current.account`, `Current.membership`).
- [ ] Buat concern `TenantScoped` & `TenantContext` di `ApplicationController`.
- [ ] Buat flow onboarding: signup -> otomatis buat `Account` pertama dengan role `owner`.
- [ ] Setup GitHub Actions workflow (`rspec`, `rubocop`, `brakeman`, `bundle-audit`).
- [ ] Setup `Dockerfile` & `config/deploy.yml` (Kamal 2) dan deploy hello-world dashboard ke VPS dengan HTTPS.
- **Exit Criteria:** User bisa daftar, login, terisolasi ke akun masing-masing, CI hijau, URL live bisa diakses publik.

### Week 2 — RBAC, Audit Log & Client Management
**Goal:** Kontrol akses berbasis role jelas, semua aksi penting terekam, dan data pelanggan siap dipakai invoice.
- [ ] Install & konfigurasi Pundit (deny-by-default di `ApplicationController`).
- [ ] Implementasikan `AccountPolicy`, `MembershipPolicy`, dan `ClientPolicy` untuk `owner`, `finance`, `staff`.
- [ ] Fitur switch tenant (jika user punya >1 membership) & invite/manage anggota (`owner` only).
- [ ] Buat model `AuditLog` + concern `Auditable` + halaman list audit log (read-only).
- [ ] Buat CRUD `Clients` lengkap dengan pencarian sederhana & Turbo Frames.
- [ ] Tulis **Tenant Isolation Request Specs** dan **Policy Specs** untuk `Clients` & `Memberships`.
- **Exit Criteria:** Staff tidak bisa mengubah role/client; Tenant A tidak bisa mengakses data Tenant B (dibuktikan oleh test).

### Week 3 — Core Invoicing Engine & PDF Generation
**Goal:** Inti bisnis SaaS berjalan rapi, akurat secara matematis, dan PDF dibuat asynchronous.
- [ ] Migrasi & model `Invoice` dan `InvoiceItem` (semua nominal `bigint`).
- [ ] Service `Invoices::TotalsCalculator` (subtotal, diskon, pajak, total).
- [ ] Service `Invoices::IssueService` (generate `invoice_number` unik per tenant, kunci immutability, catat `AuditLog`).
- [ ] Service `Invoices::VoidService` (hanya untuk invoice belum lunas, catat `AuditLog`).
- [ ] UI Form Invoice dinamis menggunakan Stimulus (tambah/hapus baris item & live preview subtotal).
- [ ] Setup Active Storage + `Invoices::GeneratePdfJob` di Solid Queue (queue `pdf`).
- [ ] Tulis unit & request specs untuk kalkulasi nominal, state transition, dan immutability.
- **Exit Criteria:** User `finance`/`owner` bisa membuat draft, menerbitkan invoice, dan mengunduh PDF hasil background job.

### Week 4 — Payment Gateway Sandbox & Idempotent Webhooks
**Goal:** Alur pembayaran end-to-end terhubung ke sandbox Midtrans dan kebal terhadap duplikasi webhook.
- [ ] Implementasikan `Payments::Providers::BaseAdapter` + `MidtransAdapter` (Snap).
- [ ] Buat model `PaymentAttempt` (`order_id` unik), `Payment`, dan `WebhookEvent`.
- [ ] Aksi "Generate Payment Link" pada invoice `issued`/`partially_paid`/`overdue`.
- [ ] Endpoint `POST /webhooks/payments/:provider`: verifikasi signature, simpan event, enqueue, return `200 OK`; enqueue ulang duplikat yang belum `processed`.
- [ ] `ProcessWebhookService`: Get Status, transaksi + `with_lock`, update `Payment` yang sama, `AuditLog`.
- [ ] `SweepWebhookEventsJob` untuk event yang tertinggal.
- [ ] Tulis test kritis:
  - Signature invalid -> `401 Unauthorized`
  - Duplicate `event_id` -> tidak membuat `Payment` kedua
  - Enqueue gagal -> event tetap terproses lewat kirim ulang atau sweeper
  - `pending` -> `settlement` meng-update `Payment` yang sama; status tidak mundur
  - Pembayaran setelah `void` -> `needs_review`; void ditolak jika `paid_amount > 0`
  - Pembayaran parsial lalu pelunasan -> status `partially_paid` -> `paid`
  - Pembayaran gagal/expired -> status invoice tidak berubah ke `paid`
- **Exit Criteria:** Simulasi pembayaran di sandbox (atau webhook curl bertanda tangan) berhasil melunasi invoice secara idempotent.

### Week 5 — Overdue & Reminders
**Goal:** Status jatuh tempo dan pengingat berjalan otomatis; sisa waktu jadi buffer Week 4.
- [ ] Job `Invoices::MarkOverdueJob` (ubah `issued`/`partially_paid` yang melewati `due_date` ke `overdue`).
- [ ] Job `Invoices::SendDueReminderJob` + Mailer `InvoiceMailer` (H-3, H-0, H+3) menggunakan provider SMTP atau Letter Opener/Resend.
- [ ] Daftarkan jadwal recurring di `config/recurring.yml` Solid Queue.
- [ ] Tulis specs untuk transition overdue dan reminder.
- **Exit Criteria:** Menjalankan job overdue/reminder 2x pada hari yang sama tidak menduplikasi perubahan atau email.

### Week 6 — Real-Time Dashboard (Hotwire) & Query Optimization
**Goal:** Dashboard terlihat hidup, responsif, dan cepat dengan bukti optimasi SQL.
- [ ] Buat Dashboard utama dengan KPI cards (Outstanding, Collected This Month, Overdue, Draft) + tabel Recent Invoices & Recent Payments.
- [ ] Integrasikan **Solid Cable + Turbo Streams** pada signed stream `[Current.account, :dashboard]` agar status invoice & KPI card otomatis berubah saat webhook pembayaran masuk.
- [ ] Tambahkan filter status, rentang tanggal, dan search pada halaman invoices.
- [ ] Buat seed data benchmark (mis. 1.000+ invoice & payment) di lokal.
- [ ] Lakukan & dokumentasikan optimasi query (Before vs After):
  - Hilangkan N+1 (`includes`, `strict_loading`).
  - Gabungkan KPI aggregation menjadi 1 query SQL dengan `FILTER (WHERE ...)`.
  - Simpan bukti `EXPLAIN ANALYZE` dan waktu response untuk README.
- **Exit Criteria:** Status invoice di tab browser berubah live tanpa refresh saat pembayaran masuk; data Before/After tersimpan rapi.

### Week 7 — AI Order-to-Draft Feature
**Goal:** Pesanan dari klien bisa diubah jadi draf invoice dengan aman.
- [ ] **AI Order-to-Draft-Invoice:**
  - Model `AiExtraction` + Active Storage attachment (validasi tipe & maks 5MB).
  - Service `Ai::ExtractOrderService` dengan prompt JSON terstruktur dan validasi/normalisasi angka.
  - Job `Ai::ExtractOrderJob` + update UI real-time via Turbo Stream saat ekstraksi selesai.
  - Halaman **Review & Confirm** di mana user memperbaiki hasil AI lalu klik "Create Draft Invoice" (tidak pernah auto-issue!).
  - Stubbed tests untuk sukses, JSON invalid, dan API timeout.
- **Exit Criteria:** Upload PO/pesanan klien menghasilkan draf invoice setelah konfirmasi user.

### Week 8 — Production Hardening, Demo Data & Portfolio README
**Goal:** Proyek siap dipamerkan ke recruiter & hiring manager dalam 60 detik pertama.
- [ ] Buat `db/seeds.rb` idempotent berisi demo tenant realistis dengan 3 akun contoh (`owner`, `finance`, `staff`) untuk login recruiter.
- [ ] Tambahkan tombol "Demo Login" opsional di halaman login khusus environment demo (atau kredensial jelas di README).
- [ ] Audit keamanan akhir: cek `brakeman`, `bundle-audit`, header keamanan, rate limit (`rack-attack` opsional), dan verifikasi tidak ada data bocor antar-tenant.
- [ ] Tulis `README.md` dalam **Bahasa Inggris** berisi:
  - Elevator pitch + badge CI + link live demo + kredensial demo.
  - Screenshot / GIF singkat alur utama (Invoice -> Webhook Live Update -> AI Order).
  - Ringkasan arsitektur & diagram (referensi `Architecture.md`).
  - Alasan keputusan teknis (ADR singkat).
  - Contoh optimasi query (**Before vs After** dengan angka nyata).
  - Cara menjalankan secara lokal.
- **Exit Criteria:** Demo live stabil, semua CI badge hijau, README lengkap & rapi di GitHub.

---

## 4. Manajemen Risiko & Mitigasi

| Risiko | Dampak | Mitigasi |
|---|---|---|
| Scope creep (ingin tambah terlalu banyak fitur) | Proyek tidak pernah selesai | Pegang ketat daftar *Out-of-Scope*; catat ide baru ke backlog pasca-launch |
| Bug race condition pada webhook pembayaran | Pembayaran tercatat 2x / saldo salah | Unique index DB + `with_lock` + RSpec test duplikasi sejak Week 4 |
| Kebocoran data antar-tenant | Fatal untuk kredibilitas portofolio | Wajib `TenantScoped` concern + request spec isolasi di setiap resource |
| API AI lambat / halusinasi / boros biaya | UX buruk & invoice salah | Jalankan async di Solid Queue, validasi JSON ketat, batasi ukuran file, wajib konfirmasi user |
| Lupa deploy hingga akhir | Tekanan debug infra menumpuk di Week 8 | **Deploy wajib di Week 1** dan deploy rutin setiap akhir minggu |

---

## 5. Checklist Kesiapan Recruiter (Portfolio Bar)

- [ ] URL live demo aktif (HTTPS) dengan waktu muat cepat.
- [ ] Tersedia akun demo siap pakai untuk mencoba role `owner`, `finance`, dan `staff`.
- [ ] GitHub Actions CI hijau dengan test pembayaran idempotent & isolasi tenant.
- [ ] README Bahasa Inggris memuat arsitektur, alasan teknis, dan bukti optimasi query (*before/after*).
- [ ] Riwayat git commit rapi, bermakna, dan bertahap (bukan satu commit raksasa di akhir).
