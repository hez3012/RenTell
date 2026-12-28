# RenTell

**RenTell: A Centralized Boarding House Recordkeeping and Tenant Management Application**

A Flutter mobile application for Android and iOS that helps boarding house owners and tenants manage rental records in one organized, role-based system — replacing scattered Messenger/SMS conversations and manual notes.

> Academic project for **Mobile Application Development** — Polytechnic University of the Philippines – Taguig.
> **Group 1 – Almi's Army (DIT 3-1):** Mariane Andrea R. Ariba · Hezekiah R. Mejilla · Mary Elizabeth S. Salvador · Clark Justin B. Vasquez

## Try RenTell

- **Fastest (no setup):** download the latest APK from [GitHub Releases](https://github.com/hez3012/RenTell/releases). Release builds will be attached there once app milestones are available. *(The project is currently in planning/early development, so no APK is published yet.)*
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
- **AI-assisted complaint analysis** — optional supporting tool only (not core functionality)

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

**Early development / planning phase.**

- ✅ Flutter development environment and Android tooling set up
- ✅ Supabase development project, CLI link, and a `health-check` Edge Function configured
- ✅ Core Flutter packages installed
- ✅ System architecture decisions documented (accounts, occupancy groups, shared billing, move-out lifecycle, account deletion, timezone standard)
- ⏳ Remaining architecture topics and database blueprint in progress
- ⏳ UI/UX design system — not started
- ⏳ Application features and database schema — not started (`lib/main.dart` is still the Flutter starter app)

Reference documents (concept paper and installation guide) are in [`docs/reference/`](docs/reference/).

## Repository Structure

```text
rentell/
├── lib/                        # Flutter application code (starter only)
├── android/ · ios/             # Platform projects (app ID com.rentell.app)
├── supabase/
│   ├── functions/health-check/ # Deployed test Edge Function
│   ├── migrations/             # Version-controlled SQL migrations (empty placeholder)
│   └── config.toml             # Supabase CLI local config
├── docs/reference/             # Concept paper and installation guide (PDF)
├── .vscode/                    # Shared editor settings (Deno config)
├── SETUP.md                    # Clone-and-run guide
├── package.json                # Supabase CLI dev dependency
└── pubspec.yaml                # Flutter dependencies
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
