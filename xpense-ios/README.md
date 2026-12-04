# Xpense

A privacy-first iOS expense tracker built with SwiftUI + SwiftData on **iOS 26** using the **Liquid Glass** design language.

**Design reference:** the interactive UX mockup (all six screens, light + dark, with the design tokens) is in [`docs/Xpense-UX-mockup.html`](docs/Xpense-UX-mockup.html) — open it in any browser. The SwiftUI code follows it screen-for-screen.

- Your data lives **only on your iPhone** (SwiftData on-device). Nothing goes to a cloud.
- App lock: **Face ID / Touch ID** or a 4–6 digit passcode.
- Sensitive fields are encrypted at rest with **AES-256-GCM** (Apple CryptoKit); the key is derived from your passcode (PBKDF2, 600k rounds) and kept in the Secure Enclave-backed Keychain.
- Features: monthly tracking, quick-add sheet (category grid + project chips + encrypted note), insights dashboard (weekly bars, monthly donut, category limits with over/near/on-track badges), projects with budgets, and a searchable PDF statement (monthly + project sections).

## Opening in Xcode

1. Install **Xcode 26.3+** (needs macOS 15+, iOS 26 SDK).
2. In a Finder/Terminal, open this folder and double-click **`Xpense/Xpense.xcodeproj`**.
3. Xcode may ask about "missing plugins" or a project backup — just click **Fix** or **Create backup**.
4. Select your **My Mac** (or your iPhone) under *Signing & Capabilities* on the project target.
5. Pick an **iPhone 17 / iOS 26 simulator** (or your device) and hit **Run (⌘R)**. The first build takes a couple of minutes.

> The deployment target is iOS 26.0 — required for the Liquid Glass APIs (`glassEffect`, `glassProminent`). Don't lower it.

## First launch flow

1. **Setup** — pick your categories (presets + custom), then set a 4–6 digit passcode and optionally enable Face ID.
2. **Lock screen** — Face ID auto-unlock when available; passcode keypad otherwise.
3. **Main app** — tabs: Month, Insights, Projects, Statement, and a quiet **+** tab that opens the quick-add sheet.

## Git workflow

The repo is ready to push:

```bash
cd xpense-ios
git init
git add .
git commit -m "Xpense v1 — Liquid Glass expense tracker"
# then: git remote add origin <your repo url> && git push -u origin main
```

On any other Mac, clone it and open the same `Xpense.xcodeproj`.

## Project map

```
Xpense/
├── XpenseApp.swift        App entry, SwiftData container
├── RootView.swift         Router: Setup → Lock → Main, app-lock timer
├── Models/Models.swift    Category, Expense, Project, CategoryLimit
├── Theme/Glass.swift      Liquid Glass background + glassCard helper
├── Security/
│   ├── KeychainStore.swift  passcode hash, vault key, salt (Secure Enclave)
│   ├── CryptoBox.swift        AES-GCM encrypt/decrypt of sensitive fields
│   └── FaceIDService.swift    LocalAuthentication wrapper
├── Screens/
│   ├── Setup/SetupFlow.swift     category picker + passcode setup
│   ├── Lock/LockView.swift       Face ID + passcode keypad
│   ├── TabRootView.swift         5-tab layout, + tab opens the add sheet
│   ├── Month/                    MonthScreen, ExpenseRow, QuickAddSheet
│   ├── Dashboard/                weekly/monthly/project views, limits
│   ├── Projects/                 list, detail, new-project sheet
│   └── Statement/                PDF statement preview + share
└── Support/
    ├── PDFRenderer.swift     UIGraphicsPDFRenderer, real searchable PDF
    └── Utils.swift           dates, money, colors
```

## Notes & next steps (not in v1)

- **Sharing projects** — deliberately left out (you asked to ignore it).
- **PDF password protection** — v1 PDFs are plain text-based (searchable). Encrypting the PDF file itself with a password needs more work; the app data on disk is already encrypted.
- **Currency** — USD only, single currency by design for v1.
- **Encrypted full backup export** — would make the "lose my phone" story safer; planned next.
- **Custom category colors/icons** — v1 custom categories pick from a fixed palette; free-form later.
