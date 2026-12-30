# DESIGN.md — RainFinance UI/UX Design System (Renovated Draft)

> **Status:** Draft — renovated with `.agents/skills/better-*` (`better-interface`, `better-accessibility`, `better-layout`, `better-typography`, `better-colors`, `better-ui`, `better-writing`, `better-motion`), `frontend-design`, and `tailwind`. Awaiting user review before rolling remaining page edits out (per `Agent.md` §8).

---

## 1. Direction & Stack

- **Product:** RainFinance — multi-tenant B2B/SME invoicing and payments SaaS (`owner`, `finance`, `staff`).
- **Aesthetic:** **Quiet Architectural Ledger** — crisp mineral neutrals, deep slate ink, structural hairline borders, zero shadow-card soup, zero gradient washes, one restrained accent (`Rain Teal`).
- **Stack:** ERB templates & partials, Hotwire (Turbo + Stimulus), Tailwind CSS v4 (`@theme` OKLCH tokens + `.dark` class strategy). No React/SPA, no unapproved UI libraries.

---

## 2. Color System (`better-colors`)

All colors live inside `@theme` in [application.css](file:///home/satya/projects/rain_finance/app/assets/tailwind/application.css) using OKLCH. No hardcoded hex literals in ERB views.

| Role | Light Token | Light Hex | Dark Token | Dark Hex |
|---|---|---|---|---|
| Page canvas | `canvas` | `#F6F8FA` | `storm-canvas` | `#0E171E` |
| Primary surface | `surface` | `#FFFFFF` | `storm-surface` | `#142029` |
| Primary text | `ink` | `#14212B` | `storm-ink` | `#E8EEF2` |
| Secondary text | `muted` | `#5B6B79` | `storm-muted` | `#91A2B0` |
| Structural border | `hairline` | `#D8E0E6` | `storm-hairline` | `#253542` |
| Primary accent | `brand-600` | `#0F6E7A` | `brand-400` | `#38A3B0` |

### Semantic Status Ramps (Never Color Alone)
- `paid` (`#1F7A4C` / `#EAF6F0`) — paired with **check icon**.
- `issued` / `partially_paid` / `pending` (`#1D5FA8` / `#ECF3FB`) — paired with **clock icon**.
- `overdue` / `failed` / `expired` (`#B42318` / `#FDEEEC`) — paired with **exclamation icon**.
- `draft` / `void` / `cancelled` (`#5B6B79` / `#EEF2F5`) — paired with **dot indicator**.
- `needs_review` (`#9A5B00` / `#FDF5E6`) — paired with **warning triangle icon**.

Rules:
- Exactly **one filled primary action** per view (`brand-600` light / `brand-400` dark). Peers use secondary bordered or quiet styles.
- Switching uses `.dark` on `<html>` only (set before first paint in `<head>`).
- Text selection uses `brand-100` (light) / `brand-600` (dark).

---

## 3. Typography (`better-typography`)

- **Face:** `Plus Jakarta Sans` (`400`, `500`, `600`, `700`). Monospace only for technical IDs (`order_id`, `provider_transaction_id`, JSON payloads).
- **Root smoothing:** `antialiased` applied once on `<body>`.
- **Wrapping:** `text-wrap: balance` on `h1`/`h2`; `text-wrap: pretty` on `p`; `text-align: start` across UI.
- **Numerals:** `tabular-nums` on every monetary amount, quantity, invoice number, count, and date/time column.
- **Mobile zoom safety:** Every compact form input/select uses `text-base sm:text-sm` (`16px` on mobile) so iOS Safari never auto-zooms.
- **Punctuation:** Proper em dash (`—`) for empty table cells and typographic dashes/quotes in rendered copy.
- **Scale:**
  - Auth sheets: `max-w-lg`, `p-7 sm:p-9`, `text-base` inputs & CTA (user-approved larger scale).
  - App page titles: `text-2xl` (`24px`, `600`, `-0.02em`).
  - Section headings: `text-base` (`16px`, `600`).
  - Body & table rows: `text-sm` (`14px`, `400`).

---

## 4. Layout & Responsiveness (`better-layout`)

- **Group with space first, borders second.** Avoid card-inside-card nesting.
- **Logical properties:** Use `ms-*`, `me-*`, `ps-*`, `pe-*`, `start-0`, `border-e`, `text-start`, `text-end` for direction-dependent layout.
- **Flex/Grid safety:** Always pair `min-w-0` on text flex children with `shrink-0` on icons and avatars.
- **Sticky chrome offset:** `scroll-padding-block-start: 4.5rem` on `html` prevents focused controls from hiding under the sticky mobile top bar.
- **Scrollable tables:** Wrap in `overflow-x-auto` with `role="region"`, `tabindex="0"`, and descriptive `aria-label` so keyboard users can scroll wide tables.
- **Widths:** `max-w-7xl` for dashboards/lists; `max-w-4xl` for invoice editor/detail sheets; `max-w-lg` for auth/onboarding sheets.

---

## 5. Accessibility (`better-accessibility`)

- **Skip link:** First focusable link inside `_app_shell.html.erb` jumps to `<main id="main-content">`.
- **Drawer focus management:** Mobile navigation drawer sets `inert` on main content when open, moves focus to the close button, closes on `Escape`, uses `overscroll-behavior: contain`, and restores focus to the trigger button on close.
- **Focus rings:** Visible `focus-visible:ring-2` (`>= 3:1`) on every interactive element. Error fields show `aria-invalid="true"` with an error-colored focus ring.
- **Announcements:** Flash messages include semantic icons, `role="alert"` (errors) / `role="status"` (notices), and `data-turbo-cache="false"`.
- **No hover-only data:** Truncated JSON/technical details use keyboard-accessible `<details>` disclosures instead of hover-only `title` tooltips.
- **Reduced motion:** Global `@media (prefers-reduced-motion: reduce)` reset disables movement/transitions.

---

## 6. UI Polish & Motion (`better-ui`, `better-motion`)

- **Concentric radii:** Outer sheet `rounded-lg` (`8px`), inner controls/badges `rounded-md` (`6px`), avatars `rounded-full`.
- **Icons:** Single-color `currentColor` SVGs with stroke matched to adjacent text (`1.75`–`2`).
- **Press feedback:** Buttons scale to `0.96` on `:active` (`150ms ease-out`), excluding disabled controls.
- **Drawer transitions:** Enter `300ms cubic-bezier(0.2, 0, 0, 1)`, exit `200ms ease-out`.
- **Theme-switch suppression:** `theme_controller.js` applies `.theme-switching` across the theme swap and flushes layout before removing it next frame — zero smeared transitions.
- **Transition specificity:** Never use `transition-all`; name exact changing properties (`transition-[background-color,scale]`, `transition-[border-color,box-shadow]`).

---

## 7. Copywriting (`better-writing`)

- Plain English default, sentence case, active verb-first CTAs (`Create draft`, `Issue invoice`, `Generate payment link`, `Download PDF`, `Void invoice`, `Save role`).
- Destructive confirmations name the action and exact consequence (`Void INV-2026-0001? Amounts stay locked and active payment links will be cancelled.`).
- Empty states orient the user and provide one clear next action.

---

## 8. Rollout Status

- **Updated foundation:** `application.css`, `theme_controller.js`, `drawer_controller.js`, `application_helper.rb`, `invoices_helper.rb`, `_app_shell.html.erb`, `_sidebar.html.erb`, `_flash_messages.html.erb`.
- **Showcase page (review first):** `app/views/invoices/show.html.erb`.
- **Pending rollout after approval:** `invoices/index`, `invoices/_form`, `clients/*`, `memberships/index`, `audit_logs/index`, `dashboard/show`.
