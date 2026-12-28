# Agent.md — RainFinance Engineering & AI Agent Guide

Dokumen ini adalah panduan operasional wajib bagi **AI coding agent** maupun developer manusia saat mengerjakan repository **RainFinance**. Setiap perubahan kode, migrasi database, job, endpoint API, maupun test harus mematuhi aturan di bawah ini.

---

> **Scope:** Subscription, REST API v1, API token, dan OpenAPI adalah **fase 2**. Jangan dikerjakan sebelum MVP di `Plan.md` live.

## 1. Konteks Proyek

- **Nama Proyek:** RainFinance
- **Deskripsi:** Multi-tenant B2B/SME Invoicing & Payments SaaS berbasis **Ruby on Rails 8**.
- **Tujuan Utama:** Portofolio siap produksi (production-ready) yang mendemonstrasikan arsitektur SaaS nyata: isolasi multi-tenant, integrasi payment gateway idempotent, background job modern tanpa Redis, dashboard real-time, REST API terdokumentasi, dan fitur AI berbasis *human-in-the-loop*.
- **Bahasa UI & Kode:** Kode, nama model/kolom, route, commit message, dan dokumentasi API ditulis dalam **Bahasa Inggris**. Copy UI boleh Bahasa Inggris (direkomendasikan untuk pasar global) atau i18n (`en` default, `id` opsional).

---

## 2. Tech Stack & Standar Versi

| Layer | Teknologi | Catatan |
|---|---|---|
| Language & Framework | Ruby 3.3+ / Rails 8.0 | Propshaft, Importmap/Bun, tanpa SPA terpisah |
| Database | PostgreSQL 16+ | Primary datastore, `bigint` untuk nominal uang |
| Frontend | Hotwire (Turbo + Stimulus) + Tailwind CSS | Utamakan server-rendered HTML & Turbo Streams |
| Async & Realtime | Solid Queue, Solid Cache, Solid Cable | Tanpa dependency Redis |
| Auth | Rails 8 Authentication Generator | Session cookie untuk Web, Bearer Token untuk API |
| Authorization | Pundit | Deny-by-default berdasarkan role per tenant |
| Multi-Tenancy | `Current.account` + `TenantScoped` concern | Shared DB/schema dengan `account_id` wajib |
| Payments | Adapter Pattern (`MidtransAdapter`; Xendit bisa ditambah nanti) | Sandbox mode, webhook idempotent |
| PDF Generation | Grover (Puppeteer) atau Prawn | Dieksekusi asynchronous lewat Solid Queue |
| AI Feature | Vision LLM API (OpenAI / Gemini) via Service Object | Output JSON terstruktur, wajib konfirmasi user |
| Testing | RSpec, FactoryBot, Faker, Shoulda Matchers, Capybara | Wajib test isolasi tenant & webhook idempotency |
| Quality & Security | RuboCop (`rubocop-rails-omakase`), Brakeman, Bundler Audit | Harus lulus di CI |
| Deployment | Docker + Kamal 2 + GitHub Actions | Zero-downtime deploy sejak minggu pertama |

---

## 3. Aturan Wajib (Non-Negotiable Rules)

### 3.1 Isolasi Multi-Tenant
1. **Setiap resource milik tenant wajib punya `account_id` (`null: false`, foreign key, indexed).**
   - Resource tenant meliputi: `memberships`, `clients`, `invoices`, `invoice_items`, `subscriptions`, `payments`, `payment_attempts`, `audit_logs`, `ai_extractions`, `api_tokens` (fase 2).
   - Pengecualian: `webhook_events.account_id` nullable karena tenant belum tentu diketahui saat event masuk; job mengisinya setelah `payment_attempts.order_id` ditemukan.
2. **Jangan pernah query model tenant secara global tanpa scope tenant** di controller, service, maupun API.
   - Selalu gunakan `Current.account` (set lewat `before_action` di `ApplicationController` dan `Api::V1::BaseController`) atau `account.invoices.find(...)`.
3. **Cross-tenant access harus gagal secara aman (`404 Not Found` atau `Pundit::NotAuthorizedError`).**
4. **Test wajib:** Setiap endpoint CRUD baru wajib memiliki minimal satu RSpec request spec yang membuktikan *Tenant A tidak bisa membaca, mengubah, atau menghapus data milik Tenant B*.
5. **Di Background Job:** Jangan pernah bergantung pada `Current.account` dari thread web. Selalu kirim `account_id` atau record ID secara eksplisit ke `perform`, lalu set ulang konteks bila diperlukan.

### 3.2 Authorization (RBAC)
Role yang tersedia pada `memberships.role`:
- `owner` — Akses penuh termasuk billing tenant, manajemen anggota, pengaturan API token, dan penghapusan draft/void.
- `finance` — Kelola client, buat/terbitkan/kirim invoice, kelola pembayaran & subscription, gunakan fitur AI order extraction, lihat audit log.
- `staff` — Lihat client dan invoice, buat **draft** invoice (termasuk dari AI extraction), **tidak boleh** menerbitkan invoice, melakukan void, mengubah pengaturan pembayaran, atau mengelola user.

Aturan:
- Semua aksi controller wajib memanggil `authorize` (Pundit).
- Jangan menaruh logika pengecekan role secara ad-hoc (`if current_user.role == "owner"`) di view atau controller. Taruh di `app/policies/`.

### 3.3 Integritas Finansial & Uang
1. **Dilarang keras menggunakan `float` atau `double` untuk uang.**
   - Simpan nominal sebagai `bigint` dalam unit terkecil (contoh: `amount_cents` atau `amount_minor`; untuk IDR tanpa sen, simpan rupiah utuh sebagai `bigint` dan simpan kolom `currency` eksplisit, default `"IDR"`).
2. **Invoice yang sudah berstatus `issued`, `partially_paid`, `paid`, atau `overdue` bersifat immutable untuk line items dan nominal.**
   - Koreksi dilakukan dengan `void` (atau credit note di fase lanjutan), bukan mengubah baris harga secara diam-diam.
3. **Gunakan transaksi database (`ActiveRecord::Base.transaction`) dan row-level locking (`with_lock`)** saat mencatat pembayaran dan mengubah status invoice agar aman dari race condition.
4. **Audit Log wajib dicatat** untuk aksi sensitif: perubahan role, penerbitan invoice, void invoice, pencatatan/refund pembayaran, pembuatan API token, dan konfirmasi hasil AI.

### 3.4 Payment Gateway & Idempotent Webhook
1. **Verifikasi signature/token webhook terlebih dahulu** sebelum memproses payload apa pun. Tolak request tidak valid dengan `401 Unauthorized`.
2. **Idempotency via database constraint:** Simpan setiap webhook ke `webhook_events` dengan unique index `(provider, event_id)`. Midtrans tidak mengirim event ID, jadi susun `event_id` dari `order_id:transaction_id:transaction_status:fraud_status`.
   - Jika `RecordNotUnique` dan event lama belum `processed`, enqueue ulang; lalu kembalikan `200 OK`.
   - `Payments::SweepWebhookEventsJob` meng-enqueue ulang event yang belum `processed` (mengatasi enqueue yang gagal). Job pemroses wajib aman dijalankan berulang.
3. **Respond cepat:** Controller webhook hanya bertugas verifikasi, simpan `webhook_events`, enqueue Solid Queue job, lalu kembalikan `200 OK`. Logika pembaruan pembayaran & invoice berjalan di job.
4. **Isolasi provider:** Jangan memanggil SDK Midtrans langsung dari controller atau model. Bungkus di `app/services/payments/providers/`.
5. **Satu transaksi, satu `Payment`:** cari berdasarkan `(provider, provider_transaction_id)` lalu update (`pending` -> `settlement`). Status final tidak boleh mundur karena notifikasi yang datang terlambat.
6. **Satu percobaan, satu `order_id`:** setiap payment link membuat `payment_attempts` baru dengan `order_id` unik (termasuk cicilan).
7. **Konfirmasi status ke gateway:** signature Midtrans tidak mencakup `transaction_status`, jadi job wajib memanggil Get Status API sebelum mengubah saldo.
8. **Void:** hanya jika `paid_amount = 0`; batalkan attempt yang masih aktif. Jika uang tetap masuk ke invoice `void`, catat `Payment`, tandai `needs_review`, jangan ubah status invoice, dan catat audit log.

### 3.5 Fitur AI (Order-to-Draft-Invoice)
Input adalah PO atau catatan pesanan **dari klien** (foto, screenshot chat, PDF), bukan nota pengeluaran dari vendor.

1. **Human-in-the-loop wajib:** AI hanya boleh menghasilkan record `ai_extractions` dan **draft** invoice (`status: :draft`). AI **tidak pernah** boleh menerbitkan invoice (`issued`) atau mengirim email ke client secara otomatis.
2. **Async processing:** Pemanggilan LLM Vision wajib dilakukan lewat Solid Queue job agar request HTTP tidak timeout.
3. **Validasi output ketat:** Parse output AI terhadap schema JSON yang ketat; sanitasi tanggal, mata uang, dan nominal integer. Jika confidence rendah atau gagal parse, tandai `status: :failed` dengan pesan error yang ramah user.
4. **Kontrol biaya & privasi:** Batasi ukuran & tipe file upload (JPEG/PNG/WEBP/PDF maks 5MB), simpan file secara private, dan gunakan environment variable untuk API key.

### 3.6 Keamanan Umum
- Dilarang commit `.env`, API key, server key payment gateway, atau `config/master.key`.
- Gunakan strong parameters di semua controller.
- Hindari raw SQL string interpolation (`where("name = '#{params[:q]}'")`). Selalu gunakan placeholder/hash conditions.
- Pastikan `rubocop`, `brakeman`, dan `bundle audit` tetap hijau.

---

## 4. Konvensi Struktur Kode

```text
app/
├── controllers/
│   ├── concerns/              # Authentication, TenantContext, ErrorHandling
│   ├── api/v1/                # REST API controllers (JSON only)
│   └── webhooks/              # Endpoint webhook payment gateway
├── models/
│   ├── concerns/              # TenantScoped, Auditable
│   └── ...
├── policies/                  # Pundit policies
├── services/
│   ├── invoices/              # IssueService, VoidService, PdfGenerator, TotalsCalculator
│   ├── payments/
│   │   ├── providers/         # MidtransAdapter, BaseAdapter
│   │   └── process_webhook_service.rb
│   ├── subscriptions/         # GenerateInvoiceService
│   └── ai/                    # ExtractOrderService
├── jobs/                      # Thin wrappers yang memanggil Service objects
└── queries/                   # Query objects untuk filter/dashboard kompleks
```

### Aturan Desain
- **Thin Controllers, Thin Jobs, Rich Services:** Controller & job hanya melakukan parsing/auth lalu mendelegasikan ke Service Object.
- **Satu Service = Satu Tanggung Jawab:** Service mengembalikan result object sederhana (mis. `Result = Struct.new(:success?, :data, :error, keyword_init: true)`).
- **Hindari callback ActiveRecord yang kompleks:** Jangan kirim email, panggil API eksternal, atau generate PDF di dalam `after_save` / `after_commit` secara tersembunyi jika alurnya lebih jelas dipanggil eksplisit dari Service Object.
- **Cegah N+1 Query:** Gunakan `includes` / `preload` / `strict_loading` pada list view dan endpoint API.

---

## 5. Standar Testing

Prioritas cakupan test:
1. **Tenant Isolation Specs** (wajib untuk semua resource tenant).
2. **RBAC / Pundit Policy Specs** (`owner` vs `finance` vs `staff`).
3. **Invoice Lifecycle & Totals Calculation** (subtotal, diskon, pajak, transisi state valid & invalid).
4. **Payment Webhook Idempotency** (duplikasi event tidak mencatat pembayaran 2x, signature invalid ditolak `401`, concurrent update aman).
5. **AI Extraction Service** (gunakan VCR/WebMock/stub; test sukses, JSON invalid, timeout API).
6. **System Spec (Happy Path minimal)** untuk login -> buat invoice -> issue -> bayar.

**Jangan memanggil API eksternal asli (Midtrans/LLM) di dalam test suite.** Selalu stub dengan WebMock atau fake adapter.

---

## 6. Perintah Penting (Developer Workflow)

```bash
# Setup lokal
bin/setup

# Jalankan server + Tailwind + Solid Queue
bin/dev

# Test suite
bundle exec rspec

# Linting & Security scan
bundle exec rubocop
bundle exec brakeman -q
bundle exec bundle-audit check --update

# Database
bin/rails db:prepare
bin/rails db:seed
```

---

## 7. Checklist Sebelum Selesai (Definition of Done)

Sebelum menyatakan sebuah task/PR selesai, agent harus memastikan:
- [ ] Perubahan mengikuti arsitektur di `Architecture.md` dan scope di `Plan.md`.
- [ ] Isolasi `account_id` dan otorisasi Pundit diterapkan di semua endpoint/query baru.
- [ ] Aksi finansial atau sensitif tercatat di `audit_logs`.
- [ ] Migrasi database memiliki index yang tepat (`account_id`, foreign keys, unique constraints).
- [ ] `bundle exec rspec` lulus tanpa error.
- [ ] `bundle exec rubocop` dan `bundle exec brakeman` lulus tanpa temuan baru.
- [ ] Tidak ada secret atau hardcoded credential yang ikut ter-commit.

---

## 8. UI & Design Skills (Wajib untuk Pekerjaan UI)

Sebelum membuat atau mengubah view, partial, atau styling:

1. Baca `.agents/skills/frontend-design/SKILL.md`.
2. Baca `.agents/skills/tailwind/SKILL.md` jika ada.
3. Baca `DESIGN.md`. Jika belum ada, buat drafnya dan minta persetujuan user sebelum menulis kode UI.

Aturan:
- Stack UI: ERB, Hotwire (Turbo + Stimulus), dan Tailwind. Jangan pakai React atau SPA.
- Jika saran skill bertentangan dengan `Agent.md`, ikuti `Agent.md`. Untuk urusan visual, `DESIGN.md` didahulukan daripada skill.
- Jangan menambah dependency atau library komponen tanpa persetujuan user.
- Kerjakan satu halaman dulu, minta review, baru terapkan ke halaman lain.
