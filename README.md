# FitTrack

A clean, local-first **SwiftUI iOS daily fitness goal tracker** paired with an optional **zero-dependency Node.js REST API backend**, unit & integration tests, an Xcode project (`FitTrack.xcodeproj`), and GitHub Actions CI workflows for both iOS and the backend.

---

## Project Structure

```text
FitTrack/
├── .github/workflows/
│   ├── ios.yml                 # macOS CI: builds & tests FitTrack on iOS Simulator
│   └── backend.yml             # Ubuntu CI: runs Node.js REST API tests
├── FitTrack.xcodeproj/         # Ready-to-open Xcode project (iOS 17.0+)
├── project.yml                 # XcodeGen spec kept in sync with FitTrack.xcodeproj
├── FitTrack/
│   ├── App/
│   │   ├── FitnessGoalTrackerApp.swift
│   │   └── AppConfiguration.swift
│   ├── Models/
│   │   ├── ActivityCategory.swift
│   │   └── FitnessGoal.swift
│   ├── Services/
│   │   ├── GoalRepository.swift      # Protocol + UserDefaults persistence
│   │   └── GoalAPIClient.swift       # async/await URLSession REST client
│   ├── Store/
│   │   └── FitnessGoalStore.swift    # ObservableObject state & optional sync
│   ├── Views/
│   │   ├── ContentView.swift
│   │   ├── DailySummaryCard.swift
│   │   ├── MetricPill.swift
│   │   ├── GoalRowView.swift
│   │   ├── GoalFormSheet.swift
│   │   └── SyncSettingsSheet.swift
│   └── Resources/
│       ├── Info.plist
│       └── Assets.xcassets/          # AccentColor + generated 1024×1024 AppIcon
├── FitTrackTests/
│   ├── FitnessGoalStoreTests.swift
│   └── GoalAPIClientTests.swift
└── backend/
    ├── package.json            # Zero external dependencies (Node >= 20)
    ├── .env.example
    ├── src/
    │   ├── server.js
    │   ├── app.js
    │   ├── validation.js
    │   └── store.js            # Atomic JSON file persistence
    └── tests/
        └── api.test.js
```

---

## Getting Started

### 1. Run the iOS App (macOS + Xcode 15+)

1. Open `FitTrack.xcodeproj` in Xcode on a Mac.
2. Choose an iOS 17+ Simulator (e.g., iPhone 15 / iPhone 16).
3. Update **Signing & Capabilities → Bundle Identifier** if deploying to a physical iPhone (default: `com.example.fittrack`).
4. Press **Cmd + R** to run, or **Cmd + U** to run `FitTrackTests`.

> Optional: If you use [XcodeGen](https://github.com/yonaskolb/XcodeGen) and add/remove files, run `xcodegen generate` to regenerate `FitTrack.xcodeproj` from `project.yml`.

### 2. Run the Optional Backend API

Requires Node.js 20+ (no `npm install` needed):

```bash
cd backend
npm start        # Starts at http://127.0.0.1:3000
npm test         # Runs integration tests via node:test
```

Configuration (environment variables, see `backend/.env.example`):
- `PORT` (default `3000`)
- `HOST` (default `127.0.0.1`)
- `DATA_FILE` (default `./data/goals.json`)
- `CORS_ORIGIN` (default `*`)

To sync from the iOS Simulator:
1. Start the backend (`npm start`).
2. In the FitTrack app, tap the cloud icon in the top-right toolbar.
3. Keep the Backend URL as `http://localhost:3000` and tap **Test Connection**, **Pull Goals from Server**, or **Push Local Goals to Server** (or enable **Auto-sync changes**).

*(Note: `Info.plist` includes `NSAllowsLocalNetworking = true` so the Simulator can talk to `http://localhost:3000` without disabling ATS globally. Use HTTPS for production servers.)*

---

## REST API Endpoints

All payloads use camelCase JSON matching Swift's `Codable` `FitnessGoal` schema:

```json
{
  "id": "E621E1F8-C36C-495A-93FC-0C247A3E6E5F",
  "title": "Morning Walk",
  "category": "Walking",
  "targetMinutes": 30,
  "targetCalories": 180,
  "isCompleted": true
}
```

| Method | Path | Description |
| :--- | :--- | :--- |
| `GET` | `/health` | Health check (`{ status: "ok", timestamp }`) |
| `GET` | `/api/v1/goals` | List all goals (`{ goals: [...] }`) |
| `POST` | `/api/v1/goals` | Create a goal (validates fields, returns `201`) |
| `PUT` | `/api/v1/goals` | Replace all goals (used by Push Sync) |
| `GET` | `/api/v1/goals/:id` | Fetch a single goal by UUID |
| `PUT` | `/api/v1/goals/:id` | Update a goal |
| `PATCH` | `/api/v1/goals/:id/toggle` | Toggle completion state |
| `DELETE` | `/api/v1/goals/:id` | Delete a goal (`204 No Content`) |
| `POST` | `/api/v1/goals/reset` | Mark all goals incomplete |
| `GET` | `/api/v1/summary` | Aggregated daily completion/minute/calorie metrics |

Validation rules (enforced identically on both iOS and backend):
- `title`: non-empty string after trimming
- `category`: `Walking`, `Cycling`, `Running`, `Strength`, or `Cardio`
- `targetMinutes`: integer `1...1440`
- `targetCalories`: integer `1...100000`

---

## Push to GitHub

```bash
git remote add origin https://github.com/Vishnu11-v/fitness-tracker.git
git branch -M main
git push -u origin main
```

Once pushed, GitHub Actions will automatically run:
- `Backend API Tests` on `ubuntu-latest`
- `iOS Build & Test` on `macos-15` (via `xcodebuild test`)

---

## What's Still Missing for Production (Next Steps)

This repository gives you a complete, runnable frontend + optional backend + tests + CI. Before shipping to the App Store or supporting multiple users in production, consider adding:

1. **Authentication & Multi-User Accounts**: The demo backend has no login/auth; add **Sign in with Apple** (iOS) + JWT/session auth so each user's goals are isolated.
2. **Production Database**: Replace the backend's local JSON file (`backend/src/store.js`) with **PostgreSQL / SQLite** (or swap `GoalRepository` on iOS to **SwiftData / CloudKit** for native Apple sync).
3. **HTTPS & Hosting**: Deploy the backend behind HTTPS (Fly.io, Render, Railway, Cloud Run, etc.) and remove or scope down local dev HTTP testing in release builds.
4. **Daily History & Automatic Midnight Reset**: Store completions per calendar date to unlock streaks, weekly charts, and automatic daily rollover.
5. **Apple Ecosystem Integrations**:
   - **HealthKit** (read workouts/calories, auto-complete goals)
   - **UserNotifications** (daily goal reminders)
   - **WidgetKit** (Home Screen / Lock Screen progress ring)
6. **App Store Release Setup**: Apple Developer Team ID, unique Bundle ID, code signing / provisioning profiles, Privacy Policy & `PrivacyInfo.xcprivacy` manifest, screenshots, and TestFlight distribution.
7. **Offline Conflict Resolution**: Currently sync is explicit pull/push or last-write-wins mutation forwarding; add timestamps/ETags or a retry queue for robust offline multi-device editing.
8. **XCUITest Suite**: Add UI tests covering the add/edit/toggle/delete/reset flows in Xcode.
