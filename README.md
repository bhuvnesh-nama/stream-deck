# Stream Deck (Mobile + Tauri Desktop Companion)

A pro-grade, hardware-inspired **Stream Deck** built with **Flutter** (`mobile/`) and **Tauri v2 + Rust** (`desktop/`), featuring a **Dark Neumorphism** UI, **circular rotary volume knobs**, **Wi-Fi / Mobile Hotspot auto-discovery**, **USB Cable (ADB) pairing**, and **6-digit pairing code** security.

## Repository Structure

```text
stream-deck/
├── desktop/                # Tauri v2 + Rust PC Companion App
│   ├── src/                # Companion WebView UI (Overview, Phone Layout, Macros, Soundboard, Devices, Logs)
│   ├── src-tauri/          # Rust backend (WebSocket :8765, UDP :8766 discovery, Windows launcher & hotkeys)
│   └── package.json
├── mobile/                 # Flutter Android & iOS Stream Deck App
│   ├── lib/
│   │   ├── models/         # Deck pages, keycaps, and telemetry models
│   │   ├── screens/        # Fullscreen landscape Stream Deck & pairing UI
│   │   ├── services/       # WebSocket/UDP/Hotspot discovery & persistent storage
│   │   ├── theme/          # Dark Neumorphism palette & shadow helpers
│   │   └── widgets/        # Rotary volume knob, keycaps, non-scrolling 5-column grid, editor sheets
│   ├── assets/images/      # Minimal 2x2 Stream Deck launcher icon & keycap assets
│   └── test/
├── .gitignore
└── README.md
```

## Features

- **Mobile (`mobile/`):**
  - Fullscreen landscape mode with status bar hidden and screen kept awake (`wakelock_plus`).
  - **Dark Neumorphism** theme with box-free icons, 5 icons per row, horizontal page sliding (no vertical scroll), and zero tap-bounce animation.
  - **Circular Rotary Volume Knob:** Rotate your finger around the dial to adjust volume smoothly, or tap the center to mute.
  - **Edit Mode:** Add/edit/delete keys & pages, 1-tap presets (`Vol Up`, `Vol Down`, `Vol Knob`, `Mute`, `YouTube`, `Chrome`, `OBS`, `Discord`, `Spotify`, `Screenshot`), drag-and-drop reordering, and local persistence (`shared_preferences`).
  - **Same Wi-Fi, Phone Hotspot & USB Cable Discovery:** Automatic UDP `8766` + `/24` subnet scan with 6-digit pairing code authentication.
- **Desktop (`desktop/`):**
  - Native **Tauri v2** app with **6-digit Pairing Code**, **1-click Windows Firewall rule**, and **USB ADB Reverse** setup.
  - **Phone Layout Editor:** Add/edit/delete phone keys, paste (`Ctrl+V`) or upload custom icons, **Browse App (`.exe`)**, or pick from **Installed Windows Apps** — auto-syncs to paired phones.
  - **Macros & Soundboard:** Bind keys to PC apps, `SendKeys` hotkeys, HTTP webhooks, PowerShell scripts, or local `.mp3`/`.wav` sound clips.

## Downloads & GitHub Auto-Build

Every push to `main` / `master` automatically builds both installers via [release.yml](file:///e:/Projects/stream-deck/.github/workflows/release.yml):
- **Android APK:** `StreamDeck-Android.apk` (under **Actions → Artifacts**, or **Releases** when pushing a `v*` tag like `v1.0.0`).
- **Windows Desktop Installer:** `Stream Deck_1.0.0_x64-setup.exe` (NSIS installer with **custom install path** selection — choose any folder like `D:\Apps\StreamDeck`) and `.msi`.

## Getting Started

### 1. Run the Desktop Companion (`desktop/`)
```powershell
cd desktop
npm install
npm run tauri dev
```

### 2. Run the Mobile App (`mobile/`)
```powershell
cd mobile
flutter pub get
flutter run
```

## Verification
```powershell
# Desktop Rust tests
cd desktop\src-tauri
cargo test

# Mobile Flutter analyze & widget tests
cd mobile
flutter analyze
flutter test
```
