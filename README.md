# 🎬 Watchy — Watch Together Movie, TV & Anime App

<p align="center">
  <strong>Discover Movies, TV Shows, and Anime — and watch them together in real time with frame-accurate playback sync, WebRTC voice/video calls, and live chat.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.10%2B-02569B?logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Architecture-Clean%20Architecture%20%2B%20BLoC-6C63FF" alt="Architecture" />
  <img src="https://img.shields.io/badge/Realtime-Firebase%20%2B%20WebRTC-FFCA28?logo=firebase&logoColor=black" alt="Firebase & WebRTC" />
  <img src="https://img.shields.io/badge/Platforms-Android%20%7C%20Web%20%7C%20Windows%20%7C%20iOS-success" alt="Platforms" />
  <img src="https://img.shields.io/badge/i18n-EN%20%7C%20FR%20%7C%20AR%20(RTL)-E50914" alt="i18n" />
</p>

---

## ✨ Standout & "Wow" Features

### 1. ⚡ Custom Real-Time Playback Sync Engine (`PlaybackSyncEngine`)
Watching together over embedded players is notoriously hard—device clocks drift, embeds ignore commands, and naive listeners cause infinite play/pause loops. Watchy solves this with a purpose-built sync engine:
- **Server-Clock Compensation (`ServerClock`)**: Subscribes to Firebase RTDB's `.info/serverTimeOffset` so every client computes playback positions against **Firebase server time** (`ServerValue.timestamp`) instead of local wall clocks.
- **Echo & Feedback Loop Prevention**: Tags every state update with a `localClientId` (`originId`) and `versionKey`, armed with a `remoteGuardDuration` (`1800ms`) to ignore self-echoes.
- **Adaptive Drift Correction & Debouncing**: Automatically seeks when drift exceeds `1000ms` (with a `400ms` seek debounce and `5s` drift-correction cooldown) plus a `3s` buffering stall watchdog.
- **Cross-Origin Embed Fallback**: If a third-party embed ignores `postMessage` play/pause/seek commands, a `1.2s` verification timer automatically reloads the player at the exact `expectedPositionMs` with matching `autoplay`.
- **Sync Countdown Overlay (`SyncCountdownOverlay`)**: Elastic `3... 2... 1` visual countdown showing who triggered a synchronized Play or Pause.

### 2. 📞 Integrated WebRTC Voice & Video Calling (`WebRTCSignaling`)
Talk and react live with friends without leaving the player:
- **Peer-to-Peer Audio & Video (`flutter_webrtc`)**: Full call lifecycle (`call-invite`, `call-accept`, `call-reject`, `call-cancel`, `call-end`) signaled over Firebase Realtime Database (`rooms/{roomId}/call`).
- **Early ICE Candidate Queueing**: Buffers remote ICE candidates that arrive before the remote SDP description is set, preventing race-condition call drops.
- **STUN + Configurable TURN Support**: Uses Google STUN servers out of the box and supports custom `TURN_URL`, `TURN_USERNAME`, and `TURN_CREDENTIAL` via `.env` for symmetric/strict NAT traversal.
- **Floating Call UI & Web Audio Fix (`CallControls`)**: Floating incoming-call card with ringtone (`ringtone.dart`), draggable/overlay video preview, and a `1x1` `RTCVideoView` mount on Web so voice-only calls reliably output remote audio.

### 3. 🛡️ Hardened Cross-Platform Video Player & Ad-Blocking
Embedded streaming players often trigger popups, redirects, and overlay hijacks. Watchy hardens playback on every target platform:
- **Web (`web_player_web.dart`)**: Wraps the player in a controlled HTML bridge that overrides `window.open`, `alert`, `confirm`, and `prompt`, runs periodic DOM ad cleanup, uses `PointerInterceptor` so Flutter overlays remain clickable above iframes, and translates Flutter commands into direct `<video>` DOM calls + multi-format `postMessage` events.
- **Android / iOS (`webview_flutter` + `MobileSyncPlayer`)**: Enforces a strict `_allowedHosts` navigation allowlist to block ad redirects (`NavigationDecision.prevent`), injects custom player CSS, and communicates via the `WatchySync` JavaScript channel.
- **Windows Desktop (`webview_windows`)**: Native Microsoft Edge WebView2 integration for desktop playback.

### 4. 💬 Live Room Chat & Graceful Disconnect Handling
- **Slide-Up Chat Panel (`ChatPanel`)**: Real-time room messaging backed by Firebase (`ChatCubit`) with auto-scroll and `PointerInterceptor` support over video embeds.
- **Partner Disconnect Overlay (`DisconnectOverlay`)**: Frosted-glass `BackdropFilter` overlay with a pulsing Wi-Fi indicator when a partner drops—giving you the choice to wait for reconnection or **"Continue watching alone"**.
- **Instant Room Sharing**: One-tap room code copy and native share sheet integration (`share_plus`).

---

## 🎯 Core Features

- **Multi-Format Content Discovery**:
  - **Movies & TV Shows** powered by **TMDB API v3** (Recent, Top Rated, Genre/Category filtering, Seasons & Episodes).
  - **Anime** powered by **Jikan API v4 (MyAnimeList)** with Top Anime, detailed metadata, and **Sub / Dub** episode playback.
- **Smart Search & Local History**: Instant search across content with persistent local search history (`SearchHistoryService` via `SharedPreferences`, up to 10 recent queries with individual delete & clear-all).
- **Multi-Language (i18n) & RTL Support**: Powered by `easy_localization` with **English (`en`)**, **French (`fr`)**, and **Arabic (`ar` with full RTL layout)** in `assets/translations/`.
- **Dynamic Theming**: Switch seamlessly between Dark Mode (Netflix-inspired `#E50914` accent) and Light Mode (`SettingsCubit`).
- **Push & Local Notifications**: `firebase_messaging` + `flutter_local_notifications` + `firebase-messaging-sw.js` (Web), complete with a high-importance Android notification channel and dedicated `NotificationsPage`.
- **CI/CD Automation**: GitHub Actions workflows for automated **Android Release APK builds** (`.github/workflows/build.yml`) and **Flutter Web deployment to GitHub Pages** (`.github/workflows/deploy.yml`).

---

## 🏗️ Architecture & Tech Stack

Watchy is built following **Clean Architecture** with feature-layered separation and dependency injection:

```text
lib/
├── core/               # Network (Dio), Theme, Services (Notifications, Search History),
│                       # Utils (ServerClock, Auth, Config, Ringtone, WebView Registry)
├── data/               # Remote Data Sources (TMDB, Jikan, Firebase RTDB, WebRTC, Chat),
│                       # Models & Repository Implementations
├── domain/             # Pure Entities, Repository Contracts & Use Cases
├── presentation/       # Cubits/BLoC, Pages (GoRouter), Sync Engine, & Reusable Widgets
├── injection_container.dart
└── main.dart
```

| Layer / Concern | Technology |
| :--- | :--- |
| **Framework** | Flutter (SDK `^3.10.3`) |
| **State Management** | `flutter_bloc` (Cubits) + `equatable` |
| **Dependency Injection** | `get_it` |
| **Navigation** | `go_router` (`StatefulShellRoute.indexedStack` for persistent tabs) |
| **Networking & Logging** | `dio`, `talker`, `talker_flutter`, `talker_dio_logger`, `talker_bloc_logger` |
| **Backend & Realtime** | Firebase (`firebase_core`, `firebase_auth`, `firebase_database`, `cloud_firestore`, `firebase_messaging`) |
| **Voice & Video Calls** | `flutter_webrtc` |
| **Video Playback** | `webview_flutter` (Android/iOS), `webview_windows` (Windows), custom HTML iframe bridge (Web) |
| **Localization & Storage** | `easy_localization`, `shared_preferences`, `cached_network_image`, `flutter_dotenv` |

---

## 🚀 Getting Started

### Prerequisites
- **Flutter SDK** (`^3.10.3`)
- **TMDB API Key** ([themoviedb.org](https://www.themoviedb.org/settings/api))
- **Firebase Project** with Authentication, Cloud Firestore, Realtime Database, and Cloud Messaging enabled
- *(Windows only)* **Microsoft Edge WebView2 Runtime**

### Setup

1. **Clone the repository**
   ```bash
   git clone <repository_url>
   cd movieapp
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Configure environment variables**
   Create a `.env` file in the project root:
   ```env
   TMDB_API_KEY=your_tmdb_api_key_here
   FIREBASE_DATABASE_URL=https://<YOUR_FIREBASE_PROJECT_ID>.firebaseio.com

   # Optional: Recommended for WebRTC calls behind strict/symmetric NATs
   TURN_URL=turn:your.turn.server:3478
   TURN_USERNAME=your_turn_username
   TURN_CREDENTIAL=your_turn_password
   ```

4. **Run the app**
   - **Android**:
     ```bash
     flutter run -d android
     ```
   - **Web (Chrome)**:
     ```bash
     flutter run -d chrome
     ```
   - **Windows Desktop**:
     ```bash
     flutter run -d windows
     ```

---

## 📦 CI/CD Workflows

- **Android APK Build** (`.github/workflows/build.yml`): Automatically builds and uploads `app-release.apk` as a workflow artifact on pushes/PRs to `main` or `master`.
- **GitHub Pages Web Deploy** (`.github/workflows/deploy.yml`): Automatically builds Flutter Web (`--base-href "/movieapp/"`) and deploys to `gh-pages` on pushes to `master`.

---

## 📝 Platform-Specific Notes

- **Android**: If building on lower-memory machines, ensure `android/gradle.properties` has adequate JVM heap allocation (e.g., `-Xmx1024m`).
- **Windows**: Requires the Edge WebView2 runtime for `webview_windows`.
- **Web**: Uses `pointer_interceptor` to ensure Flutter UI controls (chat panel, call controls, overlays) remain interactive on top of the embedded HTML `<iframe>` player.
