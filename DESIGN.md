# DESIGN.md — RainFinance Visual & UI Design System

> **Status:** Approved by user — follow this specification for all views, partials, and styling (per `Agent.md` §8).

---

## 1. Product Context & Aesthetic Direction

- **Subject:** **RainFinance** — a multi-tenant B2B/SME invoicing and payments SaaS (`owner`, `finance`, `staff` roles) built with Ruby on Rails 8, ERB, Hotwire (Turbo + Stimulus), and Tailwind CSS v4.
- **Primary Job:** Let finance teams issue accurate invoices, collect payments idempotently, track overdue balances in real time, and review AI-extracted draft invoices with zero visual noise.
- **Visual Direction:** **Quiet Architectural Ledger** — crisp, cool mineral surfaces inspired by rain-washed slate and clean accounting paper. No warm-cream editorial clichés, no dark neon accents, no gradient washes, no decorative SaaS card soup.
- **Modes:** Light and dark mode from day one via Tailwind v4 class strategy (`.dark` on `<html>`, initialized before first paint in `<head>` to avoid flash).
- **UI Stack:** ERB templates & partials, Hotwire (Turbo + Stimulus), Tailwind CSS v4 (`@theme` in `app/assets/tailwind/application.css`). No React/SPA and no unapproved UI component dependencies.

---

## 2. Color System

All colors are defined as semantic CSS tokens inside `@theme` (OKLCH in Tailwind v4) — never hardcoded hex values in ERB templates.

### Core Base Palette (Light Mode Anchors)

| Token Name | Hex | Role |
|---|---|---|
| **Cloud Paper** | `#F6F8FA` | App canvas background (cool mineral neutral) |
| **Sheet White** | `#FFFFFF` | Primary working surfaces (tables, invoice sheets, forms, sidebar) |
| **Storm Ink** | `#14212B` | Primary text, headings, key figures (deep slate-navy, not flat `#111`) |
| **Mist Slate** | `#5B6B79` | Secondary labels, helper text, muted table metadata |
| **Hairline** | `#D8E0E6` | Structural 1px borders, table row dividers, input outlines |
| **Rain Teal** | `#0F6E7A` | Brand accent, primary actions, active nav indicator, keyboard focus rings |

### Semantic Status Colors (Invoice & Payment States Only)

| State | Light Text / Dot | Light Subtle Bg | Purpose |
|---|---|---|---|
| **Paid / Settled** | `#1F7A4C` | `#EAF6F0` | Fully paid invoices, settled payments |
| **Issued / Pending** | `#1D5FA8` | `#ECF3FB` | Sent invoices awaiting payment, pending attempts |
| **Overdue / Error** | `#B42318` | `#FDEEEC` | Overdue invoices, failed AI extractions, destructive actions |
| **Draft / Void** | `#5B6B79` | `#EEF2F5` | Unissued drafts, voided records |
| **Needs Review** | `#9A5B00` | `#FDF5E6` | Partially paid or late payments on voided invoices |

### Dark Mode Pairing

| Light Role | Dark Mode Equivalent |
|---|---|
| Cloud Paper (`#F6F8FA`) | Deep Storm (`#0E171E`) |
| Sheet White (`#FFFFFF`) | Slate Sheet (`#142029`) |
| Storm Ink (`#14212B`) | Crisp Fog (`#E8EEF2`) |
| Mist Slate (`#5B6B79`) | Cool Ash (`#91A2B0`) |
| Hairline (`#D8E0E6`) | Storm Rule (`#253542`) |
| Rain Teal (`#0F6E7A`) | Bright Teal (`#38A3B0`) |

All text and interactive controls must meet **WCAG AA contrast** (`4.5:1` for body text, `3:1` for large text and UI borders) in both light and dark modes.

---

## 3. Typography

- **Primary & Display Family:** **`Plus Jakarta Sans`** (clean, legible humanist-geometric sans suited for B2B finance apps in both English and Indonesian). Loaded cleanly via self-hosted or standard stylesheet without adding npm/JS dependencies. Fallback: `ui-sans-serif, system-ui, sans-serif`.
- **Monospace:** Reserved strictly for technical values (webhook `event_id`, API tokens in Phase 2, raw JSON payloads) — **not** for small UI labels or table captions.
- **Numerals:** `tabular-nums` on every monetary amount, quantity, subtotal, tax line, invoice number, and date column so ledger rows align vertically.
- **Scale & Hierarchy:**
  - Page title: `20px–24px`, semibold (`600`), tight tracking (`-0.02em`), sentence case.
  - Section heading: `15px–16px`, semibold (`600`), sentence case.
  - Body & table cells: `14px`, regular (`400`), line length kept readable (`< 80ch` on prose/forms).
  - Helper / metadata: `12px–13px`, Mist Slate (`#5B6B79`), sentence case.
- **Avoid:**
  - ALL-CAPS tracked-out eyebrow labels above headings.
  - Accenting a single word inside a heading.
  - Joining unrelated metadata strings with middle dots (`A · B · C`) or spaced em dashes (`WORD — fragment`).
  - Appending `→` to link or button labels.

---

## 4. Layout & Wireframes

### Authenticated App Shell (Left Rail + Working Canvas)

Desktop (`md:` and up) uses a fixed `w-60` left sidebar and a constrained working canvas (`max-w-7xl` for dashboards/tables, `max-w-4xl` for invoice editor/detail sheets). Mobile collapses navigation into a Stimulus-powered slide-over drawer.

```text
+------------------+--------------------------------------------------------+
| RainFinance      |  Page title                           [Primary action] |
| [Account v]      |  Short contextual summary (optional)                   |
|------------------|--------------------------------------------------------|
| Dashboard        |  KPI strip (single hairline-divided row, no shadows)   |
| Invoices         |  Outstanding  | Collected (Mo) | Overdue   | Drafts    |
| Clients          |--------------------------------------------------------|
| Order uploads    |  Working sheet (border + Sheet White background)       |
| Audit log        |  Filters / Search                                      |
| Team             |  ----------------------------------------------------  |
|                  |  Invoice #   Client         Due date   Status   Amount |
|------------------|  INV-0042    PT Sinar       Jan 12     Issued  Rp 15M  |
| User menu        |  INV-0041    CV Maju        Jan 02     Paid    Rp  8M  |
| Light / Dark     |  INV-0040    Studio Karya   Dec 20     Overdue Rp  4M  |
+------------------+--------------------------------------------------------+
```

### Auth / Onboarding Page (Centered Single Sheet)

Unauthenticated pages (`sign in`, `sign up`, `create first workspace`) avoid bloated split-screen marketing filler. Single crisp centered sheet (`max-w-lg`, `p-7 sm:p-9`, `text-base` inputs and buttons) on Cloud Paper with clear product wordmark, concise description, form fields, and explicit active-voice CTA (`Sign in`, `Create workspace`).

```text
+--------------------------------------------------------+
|                                                        |
|                    RainFinance                         |
|         Invoicing and payments for teams               |
|                                                        |
|              +--------------------------+              |
|              | Sign in                  |              |
|              | Email                    |              |
|              | [                      ] |              |
|              | Password                 |              |
|              | [                      ] |              |
|              | [       Sign in        ] |              |
|              +--------------------------+              |
|                                                        |
+--------------------------------------------------------+
```

### Alignment & Structural Rules
- **Text & labels:** Left-aligned.
- **Currency amounts & numeric quantities:** Right-aligned with `tabular-nums`.
- **Hierarchy via borders & spacing**, not stacked drop shadows.
- **Border-radius discipline:** `rounded-lg` (8px) for sheets/panels/modals, `rounded-md` (6px) for buttons/inputs/badges, `rounded-full` only for avatars and status indicator dots.

---

## 5. Components & Interaction Rules

- **Reuse rule:** Extract repeating ERB markup (3+ uses) into partials under `app/views/shared/`. Do not introduce ViewComponent or DaisyUI/Flowbite dependencies unless explicitly approved.
- **Interactive states:** Every button, link, and input defines `hover:`, `focus-visible:ring-2`, `active:`, and `disabled:` styles. Never strip `outline` without a visible `focus-visible` ring.
- **Motion:** Restraint by default. No page-load slide/fade choreography across cards. Animate only meaningful state changes: drawer/modal transitions, inline line-item removal, and a brief subtle background highlight when a live Turbo Stream updates an invoice row after payment. Respect `prefers-reduced-motion`.
- **Responsive targets:** Verify layouts at `375px`, `768px`, `1024px`, and `1440px` with no horizontal page overflow (wide tables scroll inside their own `overflow-x-auto` wrapper).

---

## 6. Copywriting & Microcopy

- **Language:** English default (`en`) per `Agent.md`.
- **Voice:** Active, direct, plain-language, sentence case.
  - Buttons say exactly what happens: `Create draft`, `Issue invoice`, `Record payment`, `Generate payment link`, `Save changes`.
  - Match toast messages to button verbs (`Issue invoice` -> `Invoice issued`).
  - Use user terms, not internal jargon (`Order upload` instead of `AiExtraction`; `Payment link` instead of `PaymentAttempt`; `Activity log` or `Audit log` consistently).
- **Empty & error states:** Explain what is missing or wrong and give the next action cleanly — no apologies, no vague wording.

---

## 7. Design Self-Review (Against Generic Defaults)

- **Avoided:** Warm cream + terracotta editorial cliché; dark neon/acid-green aesthetic; heavy drop-shadow card grids; ALL-CAPS eyebrow labels; monospace labels; gradient hero accents.
- **Intentional choices for RainFinance:** Cool slate-rain palette (`Rain Teal` on `Cloud Paper` / `Deep Storm`), tabular ledger alignment, single hairline-divided KPI strip instead of four shadowed cards, document-first invoice sheet width (`max-w-4xl`), and restrained motion strictly tied to real-time payment updates.
- **Workflow rule (per `Agent.md` §8):** After this `DESIGN.md` is approved, implement **one page first** (e.g., Auth/Onboarding or App Shell + Dashboard), ask for review, then roll the pattern out to remaining pages.
