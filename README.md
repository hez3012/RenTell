# RenTell

**RenTell: A Centralized Boarding House Recordkeeping and Tenant Management Application**

A Flutter mobile application for Android and iOS that helps boarding house owners and tenants manage rental records in one organized, role-based system — replacing scattered Messenger/SMS conversations and manual notes.

> Academic project for **Mobile Application Development** — Polytechnic University of the Philippines – Taguig.
> **Group 1 – Almi's Army (DIT 3-1):** Mariane Andrea R. Ariba · Hezekiah R. Mejilla · Mary Elizabeth S. Salvador · Clark Justin B. Vasquez

## Try RenTell

- **Fastest (no setup):** download the signed Android APK from [GitHub Releases](https://github.com/hez3012/RenTell/releases/latest) (v1.0.2).
- **Clone and run from source:** follow [SETUP.md](SETUP.md).

## Problem

Boarding house information — tenant details, room conditions, payment records, and concerns — is often scattered across chats, texts, and handwritten notes. This makes it hard to track payments and balances, remember due dates, follow up on reported issues, and retrieve records after a tenant moves out.

## Core Features

- **Property and tenant records** — properties, rooms, occupancy groups, and confirmed tenants
- **Initial room condition documentation** — move-in condition with optional photos and tenant acknowledgment
- **Manual rental payment tracking** — shared group ledger, partial payments, balances, and statuses (Unpaid, Partially Paid, Fully Paid, Overdue)
- **Automated payment reminders** — in-app reminder 3 days before the due date; in-app and email reminders at 9:00 AM Philippine time on the due date and daily while a balance remains
- **Two-way incident and concern reporting** — Owner and Tenant reports with optional photos and status tracking
- **Concern and resolution tracking** — Submitted → Under Review → In Progress → Resolved
- **Tenant history and archiving** — closed occupancy groups preserve history; former tenants retain read-only access to their historical billing records

RenTell does **not** process online payments, transfer funds, or replace rental contracts.

## Tech Stack

| Layer | Technology |
|---|---|
| Mobile app | Flutter (Dart) — single codebase for Android and iOS |
| State management | Provider |
| Navigation | go_router |
| Backend | Supabase (PostgreSQL, Auth, Row Level Security, Storage, Edge Functions, Cron) |
| Formatting / media / time | intl, image_picker, timezone, flutter_local_notifications |
| Notifications | In-app + local scheduled banner notifications (packages installed); email via Gmail SMTP and FCM remote push planned (Option A hybrid) |
| Tooling | Supabase CLI, Deno, VS Code, Git, GitHub |

**App ID:** `com.rentell.app`

## Project Status

**Frontend foundation (mock-data phase) — in progress.**

- ✅ Full architecture, database blueprint, and UI/UX design system documented
- ✅ **Cyber Lime** theme (Material 3) with bundled Plus Jakarta Sans fonts
- ✅ Optimized logo assets (WebP) + Android/iOS app icons from the RenTell logo
- ✅ Reusable design-system widgets (buttons, inputs, cards, status pills, hero header, notification tiles, billing period cards)
- ✅ Mock data layer: models, repository contracts, mock repositories with sample data
- ✅ Router with auth/role/onboarding/enrollment guards; Splash, Welcome/Role, Owner shell (Home · Properties · Payments · More), Tenant shell (Home · Payments · Reports · More)
- ✅ **Auth & onboarding flows (mock):** Login with demo quick access, Forgot Password OTP UI, Owner/Tenant registration with password policy checklist, profile setup, Owner onboarding wizard (first property & room creation), Tenant invitation code → enrollment request → pending-verification screen
- ✅ **Owner feature screens (batch 1, mock):** Properties & Rooms management (create/edit/archive/restore/delete with guard rails), Occupancy Group setup/detail (alias, rent, due day, members, cancel setup / close group with warnings), Invitations (generate/copy/revoke/regenerate, 7-day expiry, history), Enrollment request review (accept/reject; accepting the first Setup enrollee activates the group), plus end-to-end mocked tenant enrollment flow
- ✅ **Owner feature screens (batch 2, mock):** Payments (billing period ledger, record payment with confirmation summary + disabled-while-processing guard, void + replacement with written reason, closed-group receivables), Incidents (filterable list, report form, detail with timeline and forward-only status updates requiring resolution details), Room conditions (item builder up to 50 items, draft/publish, acknowledgment status), Move-out review (approve/adjust schedule, reject/cancel with written reason), member management (remove active Additional Tenant, replace Designated Tenant), Notifications center (read/unread persistence + mark all read), Profile & settings (name/contact update, sign out); shared routes work for both roles
- ✅ **Tenant feature screens (mock):** Shared group ledger (period detail with payment history, void/replacement audit trail, no payer identity; read-only), Household concern reports (status filter, create form auto-assigned to active group with Other-details rule, read-only detail + timeline), Room condition (view published items/conditions, Designated Tenant acknowledgment with optional note + confirmation and review-only disclaimer; Additional Tenant read-only), Move-out requests (eligibility-aware list for Additional Tenant; form with PHT date/time, optional reason dropdown incl. Other specify, private message; detail + timeline; Withdraw while Pending Review; acknowledge adjusted/approved schedule; expired state; Designated Tenant explanation), dashboard pending-action/update cards + reloads, and wired More links
- ✅ 39 mock-mode Flutter tests (18 widget + 21 repository) passing, `flutter analyze` clean; live APK builds with `--dart-define-from-file=.env` and runs on the Huawei Nova 7i
- ✅ **Phase 5 backend foundation (applied to Development project):** 21 tables + indexes/constraints, RLS policies and explicit grants, 74 SQL functions + integration views/RPCs, billing summary view, 3 private Storage buckets with object policies; transactional backend smoke test passed (workflow + RLS isolation + rollback)
- ✅ **Phase 6 — Supabase Flutter integration (live mode):** compile-time client config (`SUPABASE_URL` + publishable/anon key via `.env`), `supabase_flutter` initialization, Google OAuth browser flow + Android deep link (`com.rentell.app://login-callback`), live Supabase Auth repository (session restore, email/password login, OAuth registration password + protected `complete_registration`, enrollment status RPC, invitation validation/redemption, profile updates, sign out), and Supabase repository implementations for properties/rooms, occupancy/groups/invitations/enrollment/move-out, billing, incidents, room conditions, and notifications; demo shortcuts hidden in live mode; offline mock fallback remains for widget tests when env is absent
- ✅ **Phase 7A — live password recovery + scheduled DB jobs:** Gmail SMTP + `{{ .Token }}` template + 900s OTP configured in Supabase; live Forgot Password UI (`resetPasswordForEmail` → `verifyOtp(recovery)` → `updateUser` → global sign-out) with generic responses; pg_cron jobs active for billing-period generation, move-out expiry/completion (5 min), payment D-3/due/overdue reminders (09:00 PHT; combined totals, idempotent `notification_logs`) and room-condition D+3/D+7 reminders; reminder job smoke test passed (rolled back)
- ✅ **Phase 7B — email delivery worker:** Gmail secrets set on Supabase Edge Functions; `notification-worker` deployed (nodemailer + Gmail SMTP) reading pending `notification_logs`; DB trigger queues tenant payment due/overdue emails and move-out status emails, with subject/body/attempt/error tracking; `pg_cron` + `pg_net` job `rentell-email-worker` runs every 5 minutes. Verified live: test email processed/sent to the registered account (`processed:1, sent:1, failed:0`).
- ✅ **Phase 7C — on-device local notifications (Huawei/no-GMS path):** `LocalNotificationService` (`flutter_local_notifications` + `timezone` Asia/Manila) initialized in live mode with Android `POST_NOTIFICATIONS`/boot receivers and reminder channel; `NotificationSyncService` resyncs per tenant sign-in/restore: payment due-date + 7-day overdue 09:00 PHT banners, room-condition D+3/D+7 (Designated Tenant), approved move-out schedule reminder 1 day before; generic lock-screen-safe copy and deep-link payloads; clears schedules on sign out / Owner mode
- ✅ **Phase 8 QA:** analyze clean, 39 mock-mode tests pass, full backend workflow + reminder smoke tests pass, live APK smoke tests pass; checklist in `RenTell-Docs/docs/implementation/QA_CHECKLIST.md`
- ✅ **Phase 9 release v1.0.0 → v1.0.2:** signed Android release APKs built with the project release keystore (outside Git), verified on Huawei Nova 7i, and attached to GitHub Releases. v1.0.1 fixed release-only missing `INTERNET` permission + OAuth cold-start resume; v1.0.2 fixes accepted/rejected Tenant onboarding sync (accepted membership marks profile onboarding complete; active tenants are not pulled back into invite steps; stale profile updates no longer clear `onboarding_completed_at`; app refreshes session on resume). Release signing config uses local ignored `android/key.properties` (template in `android/key.properties.example`). FCM remote push and production Supabase project remain deferred

Reference documents (concept paper and installation guide) are in [`docs/reference/`](docs/reference/).

## Repository Structure

```text
rentell/
├── lib/
│   ├── app/                    # app.dart, router (GoRouter + guards), AppSession
│   ├── core/                   # theme (Cyber Lime), widgets, utils/formatters
│   ├── data/                   # models, repository contracts, mock repositories + sample data
│   └── features/               # splash, welcome, owner/*, tenant/*
├── assets/
│   ├── fonts/                  # Plus Jakarta Sans (OFL)
│   └── images/branding/        # optimized logo WebP assets
├── android/ · ios/             # Platform projects (app ID com.rentell.app, new app icons)
├── supabase/
│   ├── functions/health-check/ # Deployed test Edge Function
│   ├── migrations/             # Version-controlled SQL migrations (empty placeholder)
│   └── config.toml             # Supabase CLI local config
├── docs/reference/             # Concept paper and installation guide (PDF)
├── test/                       # Widget tests
├── .vscode/                    # Shared editor settings (Deno config)
├── SETUP.md                    # Clone-and-run guide
├── package.json                # Supabase CLI dev dependency
└── pubspec.yaml                # Flutter dependencies, fonts, assets
```

## Getting Started (Developers)

See [SETUP.md](SETUP.md) for complete steps. Quick version:

```powershell
git clone https://github.com/hez3012/RenTell.git
cd RenTell
flutter pub get
flutter analyze
flutter run
```

Environment files (`.env*`, `supabase/.env*`), `supabase/.temp/`, `node_modules/`, build outputs, and other generated artifacts are git-ignored. Credentials and secret keys are never committed to this repository — only safe templates (`.env.example`) are tracked.
