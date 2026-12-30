# Architecture.md — RainFinance System Architecture

Dokumen ini menjelaskan arsitektur teknis, model data, alur kerja utama, keamanan, observabilitas, dan keputusan desain (**ADR**) untuk **RainFinance**, platform SaaS invoicing & pembayaran multi-tenant berbasis **Ruby on Rails 8**.

---

## 1. Tujuan & Prinsip Arsitektur

1. **Production-Grade Monolith:** Memanfaatkan kekuatan Rails 8 (*Majestic Monolith*) untuk menjaga produktivitas tinggi tanpa kompleksitas microservices prematur.
2. **Low Operational Overhead:** Menggunakan **Solid Queue**, **Solid Cache**, dan **Solid Cable** di atas **SQLite 3** (MVP lokal & single-VPS tanpa dependency Redis atau container database terpisah). Migrasi ke PostgreSQL tetap mudah bila traffic dan write concurrency meningkat.
3. **Strong Tenant Isolation:** Data antar-perusahaan (tenant) terisolasi ketat pada level aplikasi, database index, policy, dan pengujian otomatis.
4. **Financial Correctness First:** Nominal uang disimpan dalam integer unit terkecil (`bigint`), ledger pembayaran bersifat append-only, dan webhook gateway bersifat idempotent.
5. **Human-in-the-Loop AI:** Integrasi AI digunakan untuk mempercepat pekerjaan nyata (ekstraksi PO/pesanan klien ke draf invoice), bukan sekadar chatbot dekoratif, dengan kontrol penuh tetap di tangan user.

---

## 2. Gambaran Arsitektur Tingkat Tinggi

```mermaid
flowchart LR
    subgraph Clients["Clients"]
        Web["Web Browser (Hotwire)"]
        API["External API Client (REST)"]
        PGW["Payment Gateway (Midtrans)"]
    end

    subgraph Edge["Edge / Proxy"]
        KamalProxy["Kamal Proxy (TLS / Let's Encrypt)"]
    end

    subgraph App["RainFinance Rails 8 App (Docker)"]
        WebCtrl["Web Controllers + Pundit"]
        APICtrl["API v1 Controllers"]
        WebhookCtrl["Webhook Controller"]
        Services["Domain Services"]
        Worker["Solid Queue Workers"]
        Cable["Solid Cable (Turbo Streams)"]
    end

    subgraph Data["Data & External Services"]
        PG[("SQLite 3 (MVP) / PostgreSQL (Scale)")]
        Storage["Active Storage (S3 / Cloudflare R2 / Disk)"]
        LLM["Vision LLM API"]
        SMTP["SMTP / Email Provider"]
    end

    Web --> KamalProxy
    API --> KamalProxy
    PGW -->|"Signed Webhook"| KamalProxy

    KamalProxy --> WebCtrl
    KamalProxy --> APICtrl
    KamalProxy --> WebhookCtrl

    WebCtrl --> Services
    APICtrl --> Services
    WebhookCtrl -->|"Persist & Enqueue"| PG
    WebhookCtrl --> Worker

    Services --> PG
    Services --> Storage
    Services --> Cable
    Worker --> PG
    Worker --> Storage
    Worker --> LLM
    Worker --> SMTP
    Worker --> Cable
```

---

## 3. Strategi Multi-Tenancy

RainFinance menggunakan model **Shared Database, Shared Schema with Row-Level Scoping (`account_id`)**.

- **Tenant Model:** `Account` merepresentasikan satu perusahaan/UMKM.
- **User vs Membership:** Satu `User` bisa tergabung ke lebih dari satu `Account` melalui tabel join `memberships` (menyimpan `role`: `owner`, `finance`, `staff`).
- **Context Resolution:**
  - Web: `account_id` aktif disimpan di session terverifikasi (atau path prefix `/accounts/:account_slug/...` jika ingin multi-tab aman) lalu di-set ke `Current.account` dan `Current.membership`.
  - API v1: `ApiToken` terikat ke satu `account_id`, sehingga setiap Bearer token otomatis mengunci scope tenant.
  - Webhook: `account_id` di-resolve dari `payment_attempts` berdasarkan `order_id` yang tersimpan, bukan dari parameter tenant yang dipercaya mentah-mentah.
- **Database Enforcement:**
  - Composite unique index untuk identifier bisnis per tenant, contoh: `UNIQUE (account_id, invoice_number)`.
  - Opsi lanjutan (stretch goal): menambahkan PostgreSQL Row-Level Security (RLS) policy sebagai *defense-in-depth* setelah MVP selesai.

---

## 4. Entity Relationship Diagram (ERD)

```mermaid
erDiagram
    ACCOUNTS ||--o{ MEMBERSHIPS : has
    USERS ||--o{ MEMBERSHIPS : belongs_to
    ACCOUNTS ||--o{ CLIENTS : owns
    ACCOUNTS ||--o{ INVOICES : issues
    ACCOUNTS ||--o{ SUBSCRIPTIONS : manages
    ACCOUNTS ||--o{ API_TOKENS : issues
    ACCOUNTS ||--o{ AUDIT_LOGS : records
    ACCOUNTS ||--o{ AI_EXTRACTIONS : processes

    CLIENTS ||--o{ INVOICES : receives
    CLIENTS ||--o{ SUBSCRIPTIONS : subscribes
    SUBSCRIPTIONS ||--o{ INVOICES : generates

    INVOICES ||--o{ INVOICE_ITEMS : contains
    INVOICES ||--o{ PAYMENTS : settles
    INVOICES ||--o{ PAYMENT_ATTEMPTS : has
    PAYMENT_ATTEMPTS ||--o{ PAYMENTS : results_in
    INVOICES ||--o{ AI_EXTRACTIONS : drafted_from

    PAYMENTS ||--o{ WEBHOOK_EVENTS : updated_by

    ACCOUNTS {
        bigint id PK
        string name
        string slug UK
        string default_currency
        string tax_id
        jsonb settings
    }
    USERS {
        bigint id PK
        string email UK
        string password_digest
        string full_name
    }
    MEMBERSHIPS {
        bigint id PK
        bigint account_id FK
        bigint user_id FK
        string role
    }
    CLIENTS {
        bigint id PK
        bigint account_id FK
        string name
        string email
        string phone
        text billing_address
    }
    INVOICES {
        bigint id PK
        bigint account_id FK
        bigint client_id FK
        bigint subscription_id FK
        string invoice_number
        string status
        string currency
        bigint subtotal_amount
        bigint discount_amount
        bigint tax_amount
        bigint total_amount
        bigint paid_amount
        date issue_date
        date due_date
        datetime issued_at
        datetime paid_at
        datetime voided_at
    }
    INVOICE_ITEMS {
        bigint id PK
        bigint account_id FK
        bigint invoice_id FK
        string description
        decimal quantity
        bigint unit_price
        bigint line_total
    }
    SUBSCRIPTIONS {
        bigint id PK
        bigint account_id FK
        bigint client_id FK
        string name
        string interval
        string status
        bigint amount
        date next_billing_date
    }
    PAYMENT_ATTEMPTS {
        bigint id PK
        bigint account_id FK
        bigint invoice_id FK
        string provider
        string order_id UK
        string status
        bigint amount
        string payment_url
        datetime expires_at
    }
    PAYMENTS {
        bigint id PK
        bigint account_id FK
        bigint invoice_id FK
        bigint payment_attempt_id FK
        boolean needs_review
        string provider
        string provider_transaction_id
        string status
        bigint amount
        string currency
        datetime paid_at
        jsonb metadata
    }
    WEBHOOK_EVENTS {
        bigint id PK
        bigint account_id FK "nullable"
        string provider
        string event_id
        string event_type
        string status
        jsonb payload
        text error_message
        datetime processed_at
    }
    AUDIT_LOGS {
        bigint id PK
        bigint account_id FK
        bigint actor_id FK
        string action
        string auditable_type
        bigint auditable_id
        jsonb changes_data
        string ip_address
        datetime created_at
    }
    AI_EXTRACTIONS {
        bigint id PK
        bigint account_id FK
        bigint uploaded_by_id FK
        bigint invoice_id FK
        string status
        jsonb extracted_payload
        decimal confidence_score
        text error_message
    }
    API_TOKENS {
        bigint id PK
        bigint account_id FK
        bigint created_by_id FK
        string name
        string token_digest UK
        datetime last_used_at
        datetime revoked_at
    }
```

### Index Penting
- `memberships`: `UNIQUE (account_id, user_id)`
- `invoices`: `UNIQUE (account_id, invoice_number)`, `(account_id, status, due_date)`
- `payment_attempts`: `UNIQUE (provider, order_id)`, `(account_id, invoice_id)`
- `invoice_items`: `(account_id, invoice_id)`
- `payments`: `UNIQUE (provider, provider_transaction_id)`, `(account_id, invoice_id)`
- `webhook_events`: `UNIQUE (provider, event_id)`, `(status, created_at)`
- `audit_logs`: `(account_id, created_at DESC)`, `(auditable_type, auditable_id)`
- `subscriptions`: `(status, next_billing_date)`

---

## 5. Lifecycle & Alur Kerja Inti

### 5.1 State Machine Invoice

```mermaid
stateDiagram-v2
    [*] --> draft
    draft --> issued : Issue Invoice
    draft --> void : Discard / Void
    issued --> partially_paid : Partial Payment Confirmed
    issued --> paid : Full Payment Confirmed
    issued --> overdue : Due Date Passed (Job)
    issued --> void : Void (paid_amount = 0)
    partially_paid --> paid : Remaining Paid
    partially_paid --> overdue : Due Date Passed (Job)
    overdue --> paid : Full Payment Confirmed
    overdue --> void : Void (paid_amount = 0)
    paid --> [*]
    void --> [*]
```

Invoice `overdue` yang dibayar sebagian tetap `overdue` sampai lunas. Pembayaran yang masuk setelah `void` dicatat dengan `needs_review = true` tanpa mengubah status invoice.

### 5.2 Idempotent Payment Webhook Flow

```mermaid
sequenceDiagram
    participant GW as Payment Gateway
    participant WC as Webhook Controller
    participant DB as PostgreSQL
    participant SQ as Solid Queue Worker
    participant PS as ProcessWebhookService
    participant UI as Turbo Streams (Dashboard)

    GW->>WC: POST /webhooks/payments/:provider
    WC->>WC: Verify Midtrans signature_key (SHA-512)
    alt Signature Invalid
        WC-->>GW: 401 Unauthorized
    else Signature Valid
        WC->>DB: INSERT webhook_events (UNIQUE provider, event_id)
        alt Duplicate event_id
            DB-->>WC: RecordNotUnique
            opt Event belum processed
                WC->>SQ: Enqueue ulang
            end
            WC-->>GW: 200 OK (Already Received)
        else New event_id
            WC->>SQ: Enqueue ProcessWebhookJob(webhook_event_id)
            WC-->>GW: 200 OK
        end
    end

    SQ->>PS: Execute(webhook_event_id)
    PS->>GW: Get Status (konfirmasi transaction_status)
    PS->>DB: Transaction + Lock Invoice
    PS->>DB: Find or update Payment by provider_transaction_id
    PS->>DB: Recompute paid_amount & update Invoice status
    PS->>DB: Insert AuditLog & mark webhook_event processed
    PS->>UI: Broadcast KPI & Invoice Row via Solid Cable
```

`SweepWebhookEventsJob` berjalan berkala untuk meng-enqueue ulang event yang belum `processed`.

### 5.3 AI Order-to-Draft-Invoice Flow

```mermaid
sequenceDiagram
    participant U as User (Finance/Staff)
    participant C as AiExtractionsController
    participant S as Active Storage
    participant J as ExtractOrderJob
    participant AI as Vision LLM API
    participant DB as PostgreSQL

    U->>C: Upload PO / Pesanan Klien (JPEG/PNG/PDF <= 5MB)
    C->>S: Store private attachment
    C->>DB: Create ai_extraction (status: pending)
    C->>J: Enqueue ExtractOrderJob
    C-->>U: Turbo Stream "Processing order..."

    J->>AI: Send image + strict JSON extraction prompt
    AI-->>J: Structured JSON (client, date, items, qty, price)
    J->>J: Validate & normalize amounts to integer
    J->>DB: Update ai_extraction (status: completed, payload)
    J-->>U: Turbo Stream "Ready to review"

    U->>C: Review & Confirm Draft
    C->>DB: Create Draft Invoice + InvoiceItems + AuditLog
    Note over U,DB: Status tetap DRAFT. User wajib menerbitkan secara manual.
```

---

## 6. Background Jobs (Solid Queue)

| Queue | Job | Trigger | Tujuan |
|---|---|---|---|
| `payments` | `Payments::ProcessWebhookJob` | Webhook masuk | Proses status pembayaran secara idempotent |
| `pdf` | `Invoices::GeneratePdfJob` | Invoice di-issue / diminta | Render PDF & simpan ke Active Storage |
| `mailers` | `Invoices::SendDueReminderJob` | Jadwal harian | Kirim pengingat H-3, H-0, H+3, H+7 |
| `payments` | `Payments::SweepWebhookEventsJob` | Berkala (5 menit) | Enqueue ulang event yang belum `processed` |
| `default` | `Subscriptions::BillingCycleJob` (fase 2) | Jadwal harian (`01:00`) | Generate invoice otomatis dari langganan aktif |
| `default` | `Invoices::MarkOverdueJob` | Jadwal harian (`00:15`) | Ubah status invoice jatuh tempo ke `overdue` |
| `default` | `Ai::ExtractOrderJob` | Upload PO/pesanan klien | Ekstraksi OCR/Vision menjadi JSON terstruktur |

---

## 7. Real-Time Dashboard (Hotwire)

- **KPI Cards:** Total Outstanding, Collected This Month, Overdue Count, Draft Count.
- **Live Updates:** Ketika `ProcessWebhookService` menyelesaikan pembayaran atau `GeneratePdfJob` selesai merender PDF, Solid Cable mem-broadcast Turbo Stream **khusus ke stream tenant tersebut** (`turbo_stream_from [Current.account, :dashboard]`).
- **Keamanan Stream:** Stream name ditandatangani (signed stream name) oleh Turbo agar Tenant A tidak dapat menebak dan subscribe ke stream Tenant B.

---

## 8. REST API v1 (Fase 2)

- **Base URL:** `/api/v1`
- **Authentication:** `Authorization: Bearer <api_token>` (token di-hash dengan SHA-256 di kolom `token_digest`, raw token hanya ditampilkan sekali saat dibuat).
- **Endpoints Utama:**
  - `GET/POST /api/v1/clients`, `GET/PATCH /api/v1/clients/:id`
  - `GET/POST /api/v1/invoices`, `GET/PATCH /api/v1/invoices/:id`
  - `POST /api/v1/invoices/:id/issue`
  - `POST /api/v1/invoices/:id/void`
  - `GET /api/v1/invoices/:id/payments`
- **Standar Response:** JSON konsisten dengan pagination cursor/page dan format error terstruktur (`{ "error": { "code": "...", "message": "...", "details": [...] } }`).
- **Dokumentasi:** OpenAPI 3.0 spec (`swagger/v1/swagger.yaml`) dan interactive Swagger UI di `/api-docs`.

---

## 9. RBAC Matrix

| Aksi | `owner` | `finance` | `staff` |
|---|:-:|:-:|:-:|
| Lihat dashboard & laporan | ✅ | ✅ | ✅ |
| Lihat client & invoice | ✅ | ✅ | ✅ |
| Buat / edit draft invoice | ✅ | ✅ | ✅ |
| Gunakan AI order extraction | ✅ | ✅ | ✅ |
| Kelola client (create/update) | ✅ | ✅ | ❌ |
| Issue / kirim / void invoice | ✅ | ✅ | ❌ |
| Kelola subscription & catat pembayaran | ✅ | ✅ | ❌ |
| Lihat audit log | ✅ | ✅ | ❌ |
| Kelola anggota tenant & role | ✅ | ❌ | ❌ |
| Kelola API token & payment settings | ✅ | ❌ | ❌ |

---

## 10. Strategi Optimasi Query (Untuk Benchmark README)

Sebagai bukti kompetensi siap produksi, repository akan mendokumentasikan minimal 2 studi kasus optimasi nyata (sebelum vs sesudah):
1. **Dashboard Aging & KPI Aggregation:** Mengganti loop Ruby / banyak `COUNT`/`SUM` terpisah menjadi satu query SQL kondisional (`FILTER (WHERE ...)`) dengan composite index `(account_id, status, due_date)`.
2. **Invoice Index Listing (N+1 Elimination):** Mengganti lazy load `client` & `payments` dengan `includes(:client)` + counter/cached columns (`paid_amount`), lengkap dengan hasil `EXPLAIN ANALYZE` dan waktu response ms.

---

## 11. Deployment & CI/CD Topology

- **CI (GitHub Actions):**
  1. `rubocop` (linting)
  2. `brakeman` & `bundle-audit` (security scan)
  3. `rspec` dengan service PostgreSQL 16 (unit, request, policy, tenant isolation, webhook idempotency)
  4. Build Docker image check
- **CD (Kamal 2):**
  - Deploy ke single Linux VPS (DigitalOcean / Hetzner / Biznet Gio) sejak Minggu 1.
  - Accessories: PostgreSQL container (dengan automated daily backup script ke S3/R2).
  - SSL otomatis via `kamal-proxy` (Let's Encrypt).
  - Running processes: `web` (Puma) dan `job` (Solid Queue worker).

---

## 12. Architecture Decision Records (ADR)

| ID | Keputusan | Alasan | Trade-off |
|---|---|---|---|
| ADR-01 | Rails 8 Solid Queue/Cache/Cable tanpa Redis | Mengurangi biaya infra & kompleksitas ops; cukup untuk beban SME SaaS | Pada skala sangat besar, DB write load perlu dipantau atau dipisah |
| ADR-02 | Shared DB dengan `account_id` + Pundit | Hemat biaya, migrasi schema mudah, pola standar industri SaaS | Risiko data leak jika developer lupa scope (dimitigasi test wajib & Concern) |
| ADR-03 | Adapter Pattern untuk Payment Gateway | Memudahkan switch/tambah Midtrans (atau Xendit nanti) tanpa mengubah domain model | Sedikit boilerplate interface tambahan |
| ADR-04 | Integer `bigint` untuk nilai uang | Menghindari rounding bug IEEE-754 floating point | Perlu helper formatting di layer view/serializer |
| ADR-05 | AI Output wajib konfirmasi user (`draft`) | Menghindari kerugian finansial akibat halusinasi LLM | Ada 1 langkah review ekstra bagi user (justru lebih aman di B2B) |
