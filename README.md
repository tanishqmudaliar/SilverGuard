# SilverGuard

An AI-powered Android SMS scam detection app that protects users — especially senior citizens — from fraudulent text messages using on-device machine learning.

[![Download Release APK](https://img.shields.io/badge/Download-Release%20APK-4CAF50?logo=android&logoColor=white&style=for-the-badge)](https://github.com/tanishqmudaliar/SilverGuard/releases/download/v2.0.0/app-release.apk)
[![Download Debug APK](https://img.shields.io/badge/Download-Debug%20APK-FF9800?logo=android&logoColor=white&style=for-the-badge)](https://github.com/tanishqmudaliar/SilverGuard/releases/download/v2.0.0/app-debug.apk)

![Flutter](https://img.shields.io/badge/Flutter-3.47.8-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.13.7-0175C2?logo=dart&logoColor=white)
![ONNX Runtime](https://img.shields.io/badge/ONNX_Runtime-On_Device-7B68EE)
![Android](https://img.shields.io/badge/Android-Native-3DDC84?logo=android&logoColor=white)
![ML](https://img.shields.io/badge/ML-fastText-FF6F00)
![License](https://img.shields.io/badge/License-MIT-yellow.svg)
![Storage](https://img.shields.io/badge/Storage-SQLite-003B57?logo=sqlite&logoColor=white)

---

## What changed in v2.0.0

**Upgrading from v1?** Android installs SilverGuard v2 as a separate app. Open the new app, grant permissions and tap **Sync SMS**. In **Settings**, add your guardians again and choose an alert interval. The previous installation keeps its own scan history, reports and dismissals.

| Area | v1.0.0 | v2.0.0 |
| --- | --- | --- |
| Android package | `com.example.silverguard` | `com.wholetuscook.silverguard` |
| Model setup | Developers downloaded MobileBERT, a vocabulary and a config file separately. | The checkout includes a self-contained 15.4 MB fastText ONNX model. |
| Classification | WordPiece encoded the sender and body into a 128-token input for a binary classifier. | The message body supplies character n-grams and 12 numeric features. Each result includes a category and a scam probability. |
| Import | **Fetch All SMS** used the combined `flutter_sms_inbox` reader. | **Sync SMS** reads inbox and sent messages independently in batches of 250 and reconciles read status. |
| Navigation | The dashboard combined controls, statistics and scrolling message tabs. | **Messages** opens to the inbox. Each mailbox remembers its page of 25 messages. **Overview** shows scan progress and threat counts. |
| Local database | Schema 3 stored threat scores and unread decisions. | Schema 5 stores the category and preserves scores and decisions as messages move between Read and Unread. |

Both versions run inference on the device. An unread SMS with a pending decision qualifies for an alert at a scam probability of 50% or higher. **Report** sends a preview to the guardians you configured.

The sections below include expandable v1 references for the previous model, UI and setup. [Complete previous README](https://github.com/tanishqmudaliar/SilverGuard/blob/9ccfe394fe8581457b6addf57db3eb2cd9825d9c/README.md) · [v1.0.0 downloads](https://github.com/tanishqmudaliar/SilverGuard/releases/tag/v1.0.0) · [Changelog](CHANGELOG.md) · [Full diff](https://github.com/tanishqmudaliar/SilverGuard/compare/v1.0.0...v2.0.0)

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Tech Stack](#tech-stack)
- [Getting Started](#getting-started)
- [Project Structure](#project-structure)
- [Architecture Overview](#architecture-overview)
- [UI / UX Design](#ui--ux-design)
- [Data Models](#data-models)
- [Service Layer](#service-layer)
- [AI / ML Pipeline](#ai--ml-pipeline)
- [Scam Processing Architecture](#scam-processing-architecture)
- [Threat Classification](#threat-classification)
- [Notification System](#notification-system)
- [Permissions](#permissions)
- [Model Hosting](#model-hosting)
- [Database Schema](#database-schema)
- [Database Migrations](#database-migrations)
- [Performance Optimizations](#performance-optimizations)
- [Privacy & Security](#privacy--security)
- [Build Configuration](#build-configuration)
- [Configuration](#configuration)
- [Known Limitations](#known-limitations)
- [Troubleshooting](#troubleshooting)
- [Contributing](#contributing)
- [License](#license)

---

## Overview

SilverGuard is a Flutter app for Android that checks received SMS for signs of scams. The bundled fastText model runs offline through ONNX Runtime. When an unread message triggers an alert, you can dismiss it or use **Report** to send an SMS preview to your chosen guardians.

### Why SilverGuard?

SMS scam attacks disproportionately target senior citizens who may not recognize phishing patterns, fake bank alerts, or social engineering tactics. SilverGuard bridges this gap by:

- **Automating detection** — No technical knowledge required from the user
- **Alerting guardians** — Tap **Report** to notify family members or caretakers by SMS
- **Running offline** — Message classification runs locally without an internet connection
- **Using real AI** — Scores character subwords and message structure together

### Key Design Principles

1. **Privacy First**: All processing happens on-device. Zero telemetry, zero cloud calls.
2. **Offline by Default**: The app works without any internet connection after initial setup.
3. **Senior-Friendly**: Large touch targets, high-contrast dark theme, minimal navigation.
4. **Non-Intrusive**: The app queues scans and shows notifications for pending unread threats.
5. **Actionable Alerts**: Notifications include one-tap Dismiss and Report actions.

---

## Features

### Real-Time SMS Monitoring

Incoming foreground messages appear in the inbox and enter the scan queue. Use **Sync SMS** to import existing device messages. The monitoring indicator shows when scanning is available.

### AI-Powered Scam Detection

The bundled fastText model predicts four classes for received SMS. SilverGuard stores the predicted class and the scam probability with each scanned message. Pending unread messages with a scam probability of at least 50% trigger alerts.

### SMS Management

Switch between **Unread**, **Read**, and **Sent**. Each mailbox shows 25 messages per page, newest first. Tap a message for its full text, sender, timestamp and scan result. Open **Overview** to see scan progress and threat counts.

### Notification System

- **Immediate Alerts**: High-priority notifications for scam/suspicious SMS with threat percentage
- **Periodic Re-checks**: Configurable interval (5 min to 1 hour) to re-check pending alerts
- **Actionable Notifications**: Dismiss or Report directly from the notification shade
- **Background Support**: Notification actions work even when the app is killed, using a top-level `@pragma('vm:entry-point')` handler
- **Smart Guardian Detection**: Report button only appears if guardian contacts are configured
- **No-Guardian Fallback**: If Report is tapped with no guardians set, shows an info notification prompting setup

### Guardian Contacts

- Add trusted contacts from the phonebook or by manual entry
- When a scam SMS is reported, an alert is automatically sent via SMS to all guardians
- Duplicate guardian prevention (phone number uniqueness enforced)
- Alert message includes a truncated preview (100-char limit) of the scam SMS
- Silent SMS sending — no SMS compose window opens
- Multi-part SMS support for messages exceeding 160 characters
- Guardian cards show name, phone number, and date added

### Settings Page

- **Guardian Management**:
  - Add from device contacts (with multi-number picker if contact has multiple numbers)
  - Add manually via dialog (name + phone number fields)
  - Delete guardians with confirmation dialog
  - Empty state illustration when no guardians are configured
- **Notification Check Interval**:
  - Slider control with snap points at 5, 10, 15, 30, and 60 minutes
  - Live label showing current interval
  - Persisted to `SharedPreferences` across app restarts
  - Timer restarts automatically when interval changes

### Home Page Dashboard

**Messages** opens directly to the paginated inbox. **Overview** shows received, analyzed and flagged counts. Guardian contacts and notification timing are available in **Settings**.

<details>
<summary>v1.0.0 reference · Dashboard and message tabs</summary>

### Home Page Dashboard

- **Protection Status Card**: Large hero card showing active/inactive state with animated glow
- **SMS Monitoring Indicator**: Green dot when listener is active, grey when inactive
- **AI Protection Indicator**: Green dot when model is loaded, shows queue count during scanning
- **Permission Card**: Tap-to-enable card for SMS permissions
- **Fetch All SMS Button**: One-tap bulk import with loading spinner
- **Statistics Card**: Received / Analyzed / Threats breakdown with progress indicator
- **SMS Tabs**: Three-tab view (Unread / Read / Sent) with individual scroll controllers

</details>

## Tech Stack

| Layer             | Technologies                              |
| ----------------- | ----------------------------------------- |
| **Framework**     | Flutter 3.47.8, Dart 3.13.7                   |
| **Platform**      | Android (native, Kotlin)                  |
| **ML Runtime**    | ONNX Runtime (`flutter_onnxruntime`)      |
| **ML Model**      | fastText domain fusion (fine-tuned, exported to ONNX) |
| **Database**      | SQLite (`sqflite`)                        |
| **SMS Reading**   | `another_telephony`                       |
| **SMS Listening** | `another_telephony`                       |
| **SMS Sending**   | `another_telephony` (silent send)         |
| **Contacts**      | `flutter_contacts`                        |
| **Notifications** | `flutter_local_notifications`             |
| **Permissions**   | `permission_handler`                      |
| **Preferences**   | `shared_preferences`                      |
| **Path Utils**    | `path` (for database path joining)        |
| **Design**        | Material 3, dark theme, custom gradients  |

### Dependencies (pubspec.yaml)

```yaml
dependencies:
  another_telephony: ^0.4.1 # SMS import, listening and sending
  flutter_contacts: ^1.1.9+2 # Contact picker and lookup
  flutter_local_notifications: ^20.1.0 # Local notification system
  flutter_onnxruntime: ^1.6.3 # ONNX model inference
  path: ^1.9.1 # Path utilities
  permission_handler: ^12.0.1 # Runtime permissions
  shared_preferences: ^2.5.4 # Persistent key-value storage
  sqflite: ^2.4.2 # SQLite database
  unorm_dart: ^0.3.0 # Unicode normalization
```

---

## Getting Started

### Install an APK

Choose **Download Release APK** above for normal use. The debug build is for development. Both APKs use this project's Android debug signing configuration. Install one build on Android 7.0 (API 24) or later, then follow [First Run](#first-run).

### Prerequisites for building from source

- Flutter with Dart 3.11 or later (tested with Flutter 3.47.8 and Dart 3.13.7)
- Android SDK platform 36
- A local JDK 17 installation for the project's Gradle daemon
- A physical Android device (SMS APIs don't work on emulators)

### Build from source

1. **Clone the repository**

   ```bash
   git clone https://github.com/tanishqmudaliar/silverguard.git
   cd silverguard
   ```

   The trained ONNX asset is included in the repository.

2. **Install dependencies**

   ```bash
   flutter pub get
   ```

3. **Run on a physical device**

   List the available targets and replace `DEVICE_ID` with the ID of your Android phone.

   ```bash
   flutter devices
   flutter run -d DEVICE_ID
   ```

4. **Build a release APK** (optional)

   ```bash
   flutter build apk --release
   ```

   The APK will be at `build/app/outputs/flutter-apk/app-release.apk`.

### First Run

1. Tap **Grant permissions** to enable SMS monitoring.
2. Tap **Sync SMS** to import existing messages. Check **Overview** for scan progress.
3. Open **Settings** to add trusted guardian contacts.

### Useful Commands

```bash
flutter pub get          # Install dependencies
flutter run              # Run in debug mode on connected device
flutter run --release    # Run in release mode
flutter build apk        # Build release APK
flutter clean            # Clean build artifacts
flutter analyze          # Run Dart analyzer
flutter test             # Run unit tests
```

---

## Project Structure

```
silverguard/
├── lib/
│   ├── main.dart                        App entry point, HomePage, service init, SMS tabs
│   ├── models/
│   │   ├── sms_message.dart             SmsMessage, UnreadSms, ReadSms, SentSms models
│   │   └── guardian.dart                Guardian contact model
│   ├── pages/
│   │   ├── inbox_view.dart              Paginated mailboxes and message details
│   │   └── settings_page.dart           Guardian CRUD, notification interval slider
│   └── services/
│       ├── fasttext_features.dart       Unicode normalization, subwords and features
│       ├── scam_detector_service.dart   fastText ONNX inference and softmax
│       ├── scam_processor_service.dart  LIFO background processing queue
│       ├── sms_service.dart             SMS fetching, listening, storage
│       ├── contacts_service.dart        Phone number → contact name lookup
│       ├── database_helper.dart         SQLite CRUD for all 5 tables
│       ├── notification_service.dart    Scam alert notifications + actions
│       ├── permission_service.dart      Runtime permission management
│       └── sms_sender_service.dart      Silent SMS sending (guardian alerts)
├── assets/
│   ├── ml/
│   │   └── silverguard_fasttext_fusion.onnx  Self-contained fastText ONNX model

│   └── MODEL_HOSTING.md                 Model packaging instructions
├── android/
│   ├── app/
│   │   ├── build.gradle.kts             App-level Gradle config (Java 17, desugaring)
│   │   └── src/main/AndroidManifest.xml Permissions, SMS broadcast receiver
│   ├── build.gradle.kts                 Project-level Gradle config
│   └── settings.gradle.kts              Gradle settings
├── pubspec.yaml                         Flutter dependencies & asset declarations
├── analysis_options.yaml                Dart linting rules
└── README.md
```

---

## Architecture Overview

SilverGuard follows a **service-oriented singleton architecture** where each service is a lazily-initialized singleton accessed via `ServiceName.instance`. Services communicate through callbacks and direct method calls.

### Service Initialization Sequence

```
App Start (main.dart)
  │
  ├─► PermissionService.areAllPermissionsGranted()
  │     └─ If denied → Show permission card, wait for user
  │
  ├─► NotificationService.initialize()
  │     └─ Creates Android notification channels
  │     └─ Loads saved check interval from SharedPreferences
  │
  ├─► ScamProcessorService.initialize()
  │     └─► ScamDetectorService.initialize()
  │           └─ Load silverguard_fasttext_fusion.onnx → Create OrtSession
  │
  ├─► SmsService.startListeningForIncomingSms()
  │     └─ Register telephony broadcast receiver
  │     └─ Set onNewSmsReceived callback → UI refresh
  │
  ├─► ScamProcessorService.startProcessing()
  │     └─ Load unchecked messages from DB → Stack
  │     └─ Start _processLoop() (runs indefinitely)
  │     └─ Set onItemProcessed callback → UI refresh
  │
  └─► NotificationService.startPeriodicCheck()
        └─ Run _checkPendingAlerts() immediately
        └─ Start periodic Timer at configured interval
```

### Service Dependency Graph

```
┌─────────────┐     ┌──────────────────┐     ┌─────────────────┐
│  SmsService │────►│ ScamProcessor    │────►│ ScamDetector    │
│             │     │ Service          │     │ Service         │
│ • fetch     │     │                  │     │                 │
│ • listen    │     │ • LIFO stack     │     │ • tokenize      │
│ • store     │     │ • rate limiting  │     │ • ONNX infer    │
└──────┬──────┘     └────────┬─────────┘     └─────────────────┘
       │                     │
       ▼                     ▼
┌─────────────┐     ┌──────────────────┐     ┌─────────────────┐
│  Contacts   │     │ Database         │     │ Notification    │
│  Service    │     │ Helper           │     │ Service         │
│             │     │                  │     │                 │
│ • lookup    │     │ • SQLite CRUD    │     │ • alerts        │
│ • normalize │     │ • batch ops      │     │ • periodic      │
│ • variants  │     │ • statistics     │     │ • actions       │
└─────────────┘     └──────────────────┘     └────────┬────────┘
                                                      │
                                                      ▼
                                             ┌─────────────────┐
                                             │ SmsSender       │
                                             │ Service         │
                                             │                 │
                                             │ • silent send   │
                                             │ • multipart     │
                                             └─────────────────┘
```

### Data Flow: Incoming SMS

```
Android SMS_RECEIVED Broadcast
  │
  ├─► another_telephony (foreground handler)
  │     └─► SmsService._onNewSmsReceived()
  │           ├─ ContactsService.getContactName()
  │           ├─ DatabaseHelper.insertSms()        → sms table
  │           ├─ DatabaseHelper.insertUnread()      → unread table
  │           ├─ ScamProcessorService.pushIncoming() → top of stack
  │           └─ onNewSmsReceived callback → inbox refresh
  │
  └─► another_telephony (background handler)
        └─► backgroundMessageHandler() (top-level function)
              └─ Logs receipt; Sync SMS imports device history
```

### Data Flow: Scam Detection

For each queued message the detector builds fastText features, runs the ONNX graph and applies softmax. The processor saves the category and scam probability together, then checks whether the unread message needs an alert.

## UI / UX Design

The Material 3 inbox supports per-mailbox paging and message details. A separate overview shows scan statistics while the inbox keeps its place.

<details>
<summary>v1.0.0 reference · Theme and color system</summary>

### Theme

SilverGuard uses a **Material 3 dark theme** with a cyan/red accent palette designed for readability:

```dart
ColorScheme.dark(
  primary: Color(0xFF00D4FF),      // Cyan — primary actions, links, active states
  secondary: Color(0xFFFF3366),    // Red-pink — danger, scam indicators, delete
  surface: Color(0xFF121212),      // Dark grey — card backgrounds
)
scaffoldBackgroundColor: Color(0xFF0A0A0A)  // Near-black — page background
```

### Color System

| Color Code | Name         | Usage                                         |
| ---------- | ------------ | --------------------------------------------- |
| `#00D4FF`  | Cyan         | Primary brand, active states, safe indicators |
| `#0099CC`  | Dark Cyan    | Gradient endpoint, secondary brand            |
| `#FF3366`  | Red-Pink     | Scam alerts, delete buttons, danger states    |
| `#CC0033`  | Dark Red     | Gradient endpoint for danger                  |
| `#4CAF50`  | Green        | Success states, "safe" badge                  |
| `#00FF88`  | Bright Green | Active indicator dots                         |
| `#FF9800`  | Orange       | Suspicious/warning states                     |
| `#F44336`  | Red          | Scam badge, high-threat notification color    |
| `#9E9E9E`  | Grey         | Unchecked/pending states                      |
| `#1E1E1E`  | Dark Card    | Card backgrounds                              |
| `#1A1A1A`  | App Bar      | AppBar background                             |
| `#333333`  | Border       | Card borders, dividers                        |

</details>

## Data Models

### SmsMessage

The base model for raw SMS storage in the `sms` table:

```dart
{
  id: int?,
  address: String,          // Sender phone number or DLT header (e.g., "JD-SBIINB")
  body: String,             // Full message text
  date: int,                // Timestamp (milliseconds since epoch)
  type: int,                // 1 = received, 2 = sent
  read: int,                // 0 = unread, 1 = read
  serviceCenter: String?,   // SMSC address (nullable)
  createdAt: int,           // When inserted into local DB
}
```

### UnreadSms

Received messages that haven't been read, with AI classification fields:

```dart
{
  id: int?,
  address: String,
  contactName: String?,     // Resolved from device contacts (null if unknown sender)
  body: String,
  date: int,
  serviceCenter: String?,
  createdAt: int,
  updatedAt: int,           // Last modification timestamp
  threatScore: double?,     // null = not yet classified, 0.0–1.0 = AI threat level
  decision: String?,        // null = pending user action
                            // 'safe' = auto-marked (score < 0.50)
                            // 'dismissed' = user tapped Dismiss on notification
                            // 'reported' = user tapped Report, guardians alerted
}
```

The `displayName` getter returns `contactName ?? address` for UI display.

### ReadSms

The scan queue uses `ReadSms` for messages already read on the device. The database retains the prior decision for display in `InboxMessage` and for later changes to read status. Read messages skip actionable notifications.

```dart
{
  id: int?,
  address: String,
  contactName: String?,
  body: String,
  date: int,
  serviceCenter: String?,
  createdAt: int,
  updatedAt: int,
  threatScore: double?,     // null = pending, 0.0–1.0 = AI threat level
}
```

### SentSms

Messages sent by the user. No AI fields — sent messages are never scanned:

```dart
{
  id: int?,
  address: String,
  contactName: String?,
  body: String,
  date: int,
  serviceCenter: String?,
  createdAt: int,
  updatedAt: int,
}
```

### Guardian

Trusted contact who receives scam alert SMS messages:

```dart
{
  id: int?,
  name: String,             // Display name
  phone: String,            // Phone number (unique, spaces stripped)
  createdAt: int,           // When added as guardian
}
```

All models include `toMap()` for database insertion and `factory fromMap()` for database reads.

---

## Service Layer

### ScamDetectorService

Loads the bundled ONNX session, encodes the SMS body and returns the most probable category and the probability of the scam class. Each inference releases its input and output tensors.

<details>
<summary>v1.0.0 reference · Detector service and WordPiece methods</summary>

**File**: `lib/services/scam_detector_service.dart`

The core AI inference service. Singleton accessed via `ScamDetectorService.instance`.

**Responsibilities**:

- Load the ONNX model from Flutter assets
- Load and parse the WordPiece vocabulary (30,522 tokens)
- Tokenize SMS (header + body) into BERT-compatible input tensors
- Run ONNX inference and extract the threat score
- Map the score to a human-readable verdict

**Key Methods**:

| Method                      | Description                                             |
| --------------------------- | ------------------------------------------------------- |
| `initialize()`              | Load vocab.txt and silver_guard.onnx, create OrtSession |
| `detectScam(address, body)` | Tokenize, infer, return `ScamDetectionResult`           |
| `dispose()`                 | Close OrtSession and free resources                     |

**Internal `_WordPieceTokenizer`**:

| Method                 | Description                                                         |
| ---------------------- | ------------------------------------------------------------------- |
| `loadVocab(content)`   | Parse vocab.txt into `Map<String, int>`                             |
| `encode(textA, textB)` | Full BERT tokenization pipeline → `{input_ids, attention_mask}`     |
| `_basicTokenize(text)` | Clean, lowercase, split on whitespace/punctuation                   |
| `_wordPiece(word)`     | Sub-word splitting with `##` prefix; returns `[UNK]` if > 200 chars |

</details>

### ScamProcessorService

**File**: `lib/services/scam_processor_service.dart`

Background processing queue that manages the order and rate of AI inference.

**Responsibilities**:

- Maintain a LIFO stack of messages awaiting classification
- Process stack items with rate limiting per priority tier
- Push incoming SMS to the top of the stack for immediate classification
- Notify UI via callbacks when items are processed

**Key Methods**:

| Method                      | Description                                       |
| --------------------------- | ------------------------------------------------- |
| `initialize()`              | Initialize the underlying `ScamDetectorService`   |
| `startProcessing()`         | Load unchecked messages, start `_processLoop()`   |
| `pushIncoming(sms)`         | Push a new SMS to top of stack (highest priority) |
| `reloadUncheckedMessages()` | Re-query DB and rebuild the stack                 |
| `stopProcessing()`          | Stop the background loop                          |

**Callbacks**:

- `onItemProcessed(id, table, threatScore)` — Called after each item is classified
- `onProcessingComplete` — Called when the processing loop exits

### SmsService

**File**: `lib/services/sms_service.dart`

Coordinates SMS reading from the device, real-time listening, and database storage.

**Responsibilities**:

- Fetch inbox and sent SMS by provider ID in batches of 250 using `another_telephony`
- Distribute messages into `sms`, `unread`, `read`, and `sent` tables
- Listen for incoming SMS using `another_telephony`
- Resolve contact names and push new messages to the scam processor

**Key Methods**:

| Method                                             | Description                                          |
| -------------------------------------------------- | ---------------------------------------------------- |
| `fetchAndStoreAllSms()`                            | Bulk-read all device SMS, categorize, insert into DB |
| `startListeningForIncomingSms()`                   | Register foreground + background SMS handlers        |
| `getUnreadSms()` / `getReadSms()` / `getSentSms()` | Read from database                                   |
| `getStats()`                                       | Aggregate statistics from all tables                 |

**Background Handler**: The `backgroundMessageHandler()` function is a top-level `@pragma('vm:entry-point')` function required by `another_telephony` for SMS received while the app is in the background. It logs receipt in the background. Tap **Sync SMS** after reopening the app to import missed messages.

### ContactsService

**File**: `lib/services/contacts_service.dart`

Provides fast phone number → contact name lookups by pre-loading all device contacts into memory.

**Responsibilities**:

- Load all contacts with phone numbers into a `Map<String, String>`
- Generate multiple normalized phone variants for flexible matching
- Handle ISD codes (+91, +1, +44), leading zeros, and suffix matching

**Phone Variant Generation**:

For a phone number like `+91 98765 43210`, the service generates:

```
+919876543210    (full with +)
919876543210     (full digits)
9876543210       (without leading zeros)
9876543210       (last 10 digits)
19876543210      (last 11 digits) — if applicable
9876543210       (without country code 91)
```

**Matching Strategy**:

1. Generate variants of the incoming phone number
2. Try exact match against all stored variants
3. Fallback: try suffix matching from 10 digits down to 7 digits
4. Return `null` if no match found

### DatabaseHelper

**File**: `lib/services/database_helper.dart`

SQLite database manager for all five tables. Singleton with lazy initialization.

**Database**: `silverguard.db` (current schema version: 5)

**Key Features**:

- CRUD operations for all tables (sms, unread, read, sent, guardians)
- Batch insert operations for bulk SMS import performance
- Indexed columns for fast queries (`address`, `date`)
- `UNIQUE` constraints to prevent duplicate entries
- Aggregate statistics query combining counts from multiple tables
- Schema migrations (v1 → v2 → v3 → v4 → v5)

### NotificationService

**File**: `lib/services/notification_service.dart`

Manages Android local notifications with actionable buttons.

**Notification Channel**: `scam_alerts` — "Scam Alerts"

**Key Features**:

- `BigTextStyleInformation` for expandable notification content
- Two action buttons: Dismiss and Report (Report only shown if guardians exist)
- Foreground response handler (`_onNotificationResponse`)
- Background response handler (`_onBackgroundNotificationResponse`, top-level)
- Configurable periodic timer that re-checks for pending alerts
- Interval persisted to `SharedPreferences`

### PermissionService

**File**: `lib/services/permission_service.dart`

Static utility class for managing runtime permissions.

**Required Permissions**:

1. `Permission.sms` — Read and receive SMS
2. `Permission.phone` — Phone state (required by `another_telephony`)
3. `Permission.contacts` — Contact name lookup
4. `Permission.notification` — Show notifications (Android 13+)

### SmsSenderService

**File**: `lib/services/sms_sender_service.dart`

Sends SMS messages silently using the `Telephony` API without opening the compose window.

**Key Features**:

- Silent background sending (no UI)
- Automatic multipart splitting for messages > 160 characters
- Validation of empty number/body before sending

---

## AI / ML Pipeline

SilverGuard normalizes the message body, extracts character n-grams of lengths 3–5 and maps their UTF-8 CRC32 hashes to buckets 1–59999. Twelve numeric features describe links, phone numbers, currency, keywords, casing, digits, length and script.

| Tensor | Type and shape |
| --- | --- |
| `ngram_ids` | int64, one ID per n-gram |
| `offsets` | int64, `[0]` for one message |
| `tabular` | float32, `[1, 12]` |
| `logits` | float32, `[1, 4]` in ham, promotional, commercial spam, scam order |

The app applies stable softmax to the four logits. Alert decisions use the fourth probability. Sent SMS bypass classification.

The four categories appear as **Likely legitimate**, **Promotional**, **Commercial spam** and **Possible scam**. The most probable class supplies the label. An empty or whitespace-only body receives a zero scam score.

<details>
<summary>v1.0.0 reference · MobileBERT model, configuration, WordPiece and inference flow</summary>

### Model Architecture

- **Base Model**: `google/mobilebert-uncased` (24.7M parameters, optimized for mobile)
- **Fine-Tuning**: Trained on SMS scam classification datasets
- **Export Format**: ONNX (Open Neural Network Exchange) for cross-platform inference
- **Input Schema**: Two input tensors:
  - `input_ids`: Int64 tensor of shape `[1, 128]` — tokenized text
  - `attention_mask`: Int64 tensor of shape `[1, 128]` — 1 for real tokens, 0 for padding
- **Output**: Single float `threat_score` — softmax probability for the scam class
- **Max Sequence Length**: 128 tokens

### Model Configuration (`model_config.json`)

```json
{
  "max_length": 128,
  "do_lower_case": true,
  "model_type": "mobilebert",
  "vocab_file": "vocab.txt",
  "model_file": "silver_guard.onnx",
  "labels": {
    "0": "ham",
    "1": "scam"
  },
  "input_names": ["input_ids", "attention_mask"],
  "output_name": "threat_score",
  "input_format": "HEADER [SEP] message_text"
}
```

### WordPiece Tokenizer

The app includes a **complete WordPiece tokenizer** implementation in Dart that mirrors the `google/mobilebert-uncased` tokenization pipeline. This avoids any dependency on Python or external tokenizer libraries.

#### Vocabulary

- **File**: `vocab.txt` — One token per line, 30,522 tokens total
- **Special Tokens**:
  - `[PAD]` = 0 — Padding token
  - `[UNK]` = 100 — Unknown token (for out-of-vocabulary words)
  - `[CLS]` = 101 — Classification token (start of sequence)
  - `[SEP]` = 102 — Separator token (between segments / end of sequence)

#### Tokenization Pipeline

```
Input: address = "JD-SBIINB", body = "Dear customer, your account..."

Step 1 — Text Cleaning:
  • Remove null bytes, replacement characters, control chars
  • Normalize tabs/newlines/carriage returns to spaces
  • Keep printable characters

Step 2 — Lowercasing:
  address → "jd-sbiinb"
  body → "dear customer, your account..."

Step 3 — Basic Tokenization:
  Split on whitespace and punctuation (punctuation becomes its own token)
  "jd-sbiinb" → ["jd", "-", "sbi", "##in", "##b"]
  "dear customer, your account..." → ["dear", "customer", ",", "your", "account", ".", ".", "."]

Step 4 — WordPiece Sub-word Splitting:
  For each basic token, find the longest matching prefix in vocab:
  "customer"  → ["customer"]        (in vocab)
  "sbiinb"    → ["sb", "##iin", "##b"] (sub-word split)
  Words > 200 chars → [UNK]

Step 5 — Encoding with Special Tokens:
  [CLS] jd - sb ##iin ##b [SEP] dear customer , your account . . . [SEP] [PAD] [PAD] ...

Step 6 — Create Tensors:
  input_ids:      [101, 29421, 118, 24829, ...tokens..., 102, 0, 0, ...]  (length 128)
  attention_mask: [1,   1,     1,   1,     ...1s...,     1,   0, 0, ...]  (length 128)
```

#### Truncation Strategy

When `text_a + text_b` exceeds the 128-token budget (minus 3 special tokens = 125 usable tokens):

1. Compare lengths of tokenized `text_a` and `text_b`
2. Remove one token at a time from the **longer** sequence
3. Alternate until total fits within budget
4. This ensures both inputs are preserved as much as possible

### Inference Flow

```
SMS Received
  │
  ├─ Tokenize:
  │   address (text_a) + body (text_b) → {input_ids, attention_mask}
  │
  ├─ Create Tensors:
  │   Int64List → OrtValue.fromList(data, [1, 128])
  │
  ├─ Run Inference:
  │   session.run({'input_ids': tensor, 'attention_mask': tensor})
  │
  ├─ Extract Score:
  │   results['threat_score'] → double (0.0 to 1.0)
  │
  ├─ Create Verdict:
  │   ≥ 0.80 → HIGH RISK SCAM
  │   ≥ 0.55 → LIKELY SCAM
  │   ≥ 0.40 → BORDERLINE
  │   < 0.40 → SAFE
  │
  ├─ Clean Up:
  │   Dispose input tensors and output tensors
  │
  └─ Return ScamDetectionResult {threatScore, verdict, note, isScam}
```

### Empty Message Handling

If the message body is empty or whitespace-only, the detector immediately returns:

```dart
ScamDetectionResult(
  threatScore: 0.0,
  verdict: 'EMPTY',
  note: 'Empty message body',
  isScam: false,
)
```

</details>

## Scam Processing Architecture

The `ScamProcessorService` uses a **LIFO (Last-In-First-Out) stack** with three priority levels to ensure new incoming messages are classified first while still processing the backlog.

### Priority Levels

| Priority   | Source              | Delay Between Items | Position in Stack     | Use Case                         |
| ---------- | ------------------- | ------------------- | --------------------- | -------------------------------- |
| `incoming` | New SMS (real-time) | 50ms                | Top (processed first) | User just received a message     |
| `unread`   | Existing unread SMS | 150ms               | Middle                | Pre-existing unread messages     |
| `read`     | Existing read SMS   | 400ms               | Bottom                | Historical messages, low urgency |

### Stack Loading Order

When `startProcessing()` is called:

1. Query `read` table for `threat_score IS NULL`, ordered by `date ASC` (oldest first)
2. Push all read messages onto the stack → they form the **bottom**
3. Query `unread` table for `threat_score IS NULL`, ordered by `date ASC`
4. Push all unread messages onto the stack → they form the **top**

Since it's LIFO, unread messages (on top) are processed before read messages (on bottom).

### Processing Loop

The processor scans the newest pending message in priority order, saves its category and score, and raises any required alert. It waits for more messages when the stack is empty.

### Wake-Up Mechanism

When the stack is empty, the loop awaits a `Completer`. It is woken up when:

- `pushIncoming()` is called (new SMS arrives)
- `reloadUncheckedMessages()` is called (user taps Sync SMS)

The Completer is completed and set to `null`, allowing the loop to continue.

---

## Threat Classification

The message view shows the predicted category. Overview groups scam probabilities below 30% as safe, 30% to below 50% as uncertain, 50% to below 70% as suspicious, and 70% or higher as scam. Pending unread messages qualify for notifications starting at 50%.

<details>
<summary>v1.0.0 reference · Earlier verdict table</summary>

| Threat Score  | Verdict        | isScam | Auto Decision (Unread) | Notification |
| ------------- | -------------- | ------ | ---------------------- | ------------ |
| `< 0.30`      | SAFE           | false  | `safe` (auto-mark)     | No           |
| `0.30 – 0.39` | SAFE           | false  | `safe` (auto-mark)     | No           |
| `0.40 – 0.49` | BORDERLINE     | false  | `safe` (auto-mark)     | No           |
| `0.50 – 0.54` | LIKELY SCAM    | true   | —                      | Yes          |
| `0.55 – 0.69` | LIKELY SCAM    | true   | —                      | Yes          |
| `0.70 – 0.79` | LIKELY SCAM    | true   | —                      | Yes          |
| `≥ 0.80`      | HIGH RISK SCAM | true   | —                      | Yes          |

</details>

### Decision States

| Decision    | How It's Set                        | Meaning                                 |
| ----------- | ----------------------------------- | --------------------------------------- |
| `null`      | Default                             | Not yet reviewed by user or auto-system |
| `safe`      | Auto-set when `threat_score < 0.50` | AI determined the message is safe       |
| `dismissed` | User taps "Dismiss" on notification | User acknowledged and dismissed         |
| `reported`  | User taps "Report" on notification  | Guardians were alerted via SMS          |

### Notification Trigger Logic

A notification is shown when ALL of the following are true:

1. The message is from the `unread` table
2. `threat_score ≥ 0.50`
3. `NotificationService` is initialized
4. The message still has a pending decision (`decision IS NULL`). Periodic checks use this same condition.

---

## Notification System

### Scam Alert Notifications

When the AI detects a suspicious or scam SMS (threat_score ≥ 0.50), a notification is shown:

**Channel**: `scam_alerts` — "Scam Alerts"

**Visual Appearance**:

- **Color**: Red (`#F44336`) for scam (≥ 0.70), Orange (`#FF9800`) for suspicious (0.50–0.69)
- **Title**: `SCAM DETECTED` or `SUSPICIOUS SMS`
- **Body**: `From <address>: <truncated body (80 chars)>`
- **Expanded**: `BigTextStyleInformation` showing full sender and body
- **Summary**: `Tap to open app`

**Action Buttons**:

| Action    | Behavior                                                                             |
| --------- | ------------------------------------------------------------------------------------ |
| `Dismiss` | Sets `decision = 'dismissed'` in unread table; cancels the notification              |
| `Report`  | Sets `decision = 'reported'`; sends SMS alert to all guardians; cancels notification |

The `Report` button is only included if at least one guardian contact exists. If the user taps Report but no guardians are configured (edge case: guardians deleted between notification show and tap), an informational notification is shown instead:

```
Title: "No Guardian Contact Set"
Body: "Please add a guardian contact in Settings to enable scam reporting."
```

### Notification Payload

Each notification carries a JSON payload for action handling:

```json
{
  "id": 42,
  "table": "unread",
  "address": "+919876543210",
  "body": "Dear customer, your account has been...",
  "threatScore": 0.87
}
```

### Background Action Handler

Notification actions must work even when the app is killed. This is achieved with a top-level `@pragma('vm:entry-point')` function:

```dart
@pragma('vm:entry-point')
void _onBackgroundNotificationResponse(NotificationResponse response) async {
  // Parse payload JSON
  // Cancel notification
  // Update database decision
  // If Report: send SMS to all guardians
}
```

This function runs in a separate isolate. It directly accesses `DatabaseHelper` and `SmsSenderService` without going through the main app lifecycle.

### Periodic Checks

The `NotificationService` runs a periodic timer to catch pending alerts:

```
Timer.periodic(Duration(minutes: interval), (_) => _checkPendingAlerts())
```

**Query**: `SELECT * FROM unread WHERE decision IS NULL AND threat_score IS NOT NULL AND threat_score >= 0.50 ORDER BY date DESC`

Each result triggers a `showScamAlert()` call, re-firing the notification if the user hasn't acted on it.

**Default Interval**: 30 minutes

**Configurable Values**: 5, 10, 15, 30, or 60 minutes (stored in `SharedPreferences` under key `notification_check_interval_minutes`)

---

## Permissions

| Permission             | Android Manifest                        | Purpose                                                 |
| ---------------------- | --------------------------------------- | ------------------------------------------------------- |
| **READ_SMS**           | `android.permission.READ_SMS`           | Read existing SMS from device inbox (bulk import)       |
| **SEND_SMS**           | `android.permission.SEND_SMS`           | Send guardian alert SMS silently in background          |
| **RECEIVE_SMS**        | `android.permission.RECEIVE_SMS`        | Listen for incoming SMS via broadcast receiver          |
| **READ_PHONE_STATE**   | `android.permission.READ_PHONE_STATE`   | Required by `another_telephony` for SMS functions       |
| **READ_CONTACTS**      | `android.permission.READ_CONTACTS`      | Load device contacts for phone number resolution        |
| **POST_NOTIFICATIONS** | `android.permission.POST_NOTIFICATIONS` | Show scam alert notifications (required on Android 13+) |

### Permission Request Flow

```
App Launch
  │
  ├─ PermissionService.areAllPermissionsGranted()
  │   └─ Check all 4 permissions
  │
  ├─ If all granted:
  │   └─ Proceed to _startServices()
  │
  └─ If any denied:
      └─ Show the "Grant permissions" button
          │
          ├─ User taps "Grant permissions"
          │   └─ PermissionService.requestAllPermissions()
          │       ├─ If all granted → _startServices()
          │       └─ If any denied:
          │           ├─ Check isAnyPermissionPermanentlyDenied()
          │           └─ If permanently denied → Show dialog:
          │               "Please enable in app settings"
          │               [CANCEL] [OPEN SETTINGS]
          │
          └─ PermissionService.openSettings()
              └─ Opens Android app settings page
```

### Permanently Denied Handling

If a permission is permanently denied (user selected "Don't ask again"), the app shows an `AlertDialog` with two options:

1. **CANCEL**: Dismiss the dialog; app continues with limited functionality
2. **OPEN SETTINGS**: Opens Android's app-specific settings page where the user can manually toggle permissions

---

## Model Hosting

The APK includes a self-contained fastText ONNX graph with its learned embeddings. To package a new training export, follow the [model packaging instructions](assets/MODEL_HOSTING.md).

<details>
<summary>v1.0.0 reference · External model hosting and setup for older builds</summary>

The trained ONNX model (`silver_guard.onnx`) exceeds GitHub's 100MB file size limit and is hosted externally on Hugging Face:

👉 **https://huggingface.co/tanishqmudaliar/SilverGuard**

### Available Files

| File                | Size    | Description                                         |
| ------------------- | ------- | --------------------------------------------------- |
| `silver_guard.onnx` | ~100MB+ | Fine-tuned MobileBERT ONNX model for scam detection |
| `vocab.txt`         | ~227KB  | WordPiece vocabulary — 30,522 tokens, one per line  |
| `model_config.json` | <1KB    | Model configuration (labels, I/O tensor names)      |

### Setup Instructions

1. Visit https://huggingface.co/tanishqmudaliar/SilverGuard
2. Download all three files
3. Place them in the `assets/ml/` directory:

```
assets/ml/
├── silver_guard.onnx
├── vocab.txt
└── model_config.json
```

4. Ensure `pubspec.yaml` includes the asset declaration:

```yaml
flutter:
  assets:
    - assets/ml/
```

5. Run `flutter clean && flutter pub get` before building

### Why External Hosting?

- GitHub enforces a strict **100MB** file size limit per file
- Git LFS is an option but adds complexity and bandwidth costs
- Hugging Face provides free, versioned model hosting optimized for ML artifacts
- Separating code from model weights follows ML best practices

</details>

## Database Schema

SilverGuard uses SQLite (`silverguard.db`, schema version 5) with five tables:

### `sms` — Raw SMS Storage

Stores every SMS fetched from the device, exactly as received. This is the source-of-truth table.

| Column           | Type    | Constraint  | Description                |
| ---------------- | ------- | ----------- | -------------------------- |
| `id`             | INTEGER | PRIMARY KEY | Auto-increment             |
| `address`        | TEXT    | NOT NULL    | Sender address             |
| `body`           | TEXT    | NOT NULL    | Message body               |
| `date`           | INTEGER | NOT NULL    | Timestamp (ms since epoch) |
| `type`           | INTEGER | NOT NULL    | 1 = received, 2 = sent     |
| `read`           | INTEGER | NOT NULL    | 0 = unread, 1 = read       |
| `service_center` | TEXT    | —           | Service center (nullable)  |
| `created_at`     | INTEGER | NOT NULL    | When inserted into app DB  |

**Unique Constraint**: `UNIQUE(address, date, body)` — Prevents duplicate entries on re-fetch.

**Indexes**: `idx_sms_address` on `address`, `idx_sms_date` on `date`

### `unread` — Received + Unread (with AI scoring)

Received messages that haven't been read by the user. These are the primary targets for scam detection.

| Column           | Type    | Constraint  | Description                                         |
| ---------------- | ------- | ----------- | --------------------------------------------------- |
| `id`             | INTEGER | PRIMARY KEY | Auto-increment                                      |
| `address`        | TEXT    | NOT NULL    | Sender address                                      |
| `contact_name`   | TEXT    | —           | Resolved contact name (nullable)                    |
| `body`           | TEXT    | NOT NULL    | Message body                                        |
| `date`           | INTEGER | NOT NULL    | Timestamp                                           |
| `service_center` | TEXT    | —           | Service center (nullable)                           |
| `created_at`     | INTEGER | NOT NULL    | When inserted                                       |
| `updated_at`     | INTEGER | NOT NULL    | Last modification                                   |
| `threat_score`   | REAL    | —           | AI threat score 0.0–1.0 (NULL = not yet classified) |
| `category` | TEXT | Nullable | Predicted fastText category |
| `decision`       | TEXT    | —           | `safe` / `dismissed` / `reported` (NULL = pending)  |

**Unique Constraint**: `UNIQUE(address, date, body)`

**Indexes**: `idx_unread_address` on `address`, `idx_unread_date` on `date`

### `read` — Received + Read (with AI scoring)

Read messages retain their classification and any prior alert decision. Only unread messages trigger alerts.

| Column           | Type    | Constraint  | Description                                         |
| ---------------- | ------- | ----------- | --------------------------------------------------- |
| `id`             | INTEGER | PRIMARY KEY | Auto-increment                                      |
| `address`        | TEXT    | NOT NULL    | Sender address                                      |
| `contact_name`   | TEXT    | —           | Resolved contact name                               |
| `body`           | TEXT    | NOT NULL    | Message body                                        |
| `date`           | INTEGER | NOT NULL    | Timestamp                                           |
| `service_center` | TEXT    | —           | Service center                                      |
| `created_at`     | INTEGER | NOT NULL    | When inserted                                       |
| `updated_at`     | INTEGER | NOT NULL    | Last modification                                   |
| `threat_score`   | REAL    | —           | AI threat score 0.0–1.0 (NULL = not yet classified) |
| `category` | TEXT | Nullable | Predicted fastText category |
| `decision` | TEXT | Nullable | Prior alert decision retained during sync |

**Indexes**: `idx_read_address`, `idx_read_date`

### `sent` — Sent Messages

Messages sent by the user. No AI fields — sent messages are never scanned.

| Column           | Type    | Constraint  | Description           |
| ---------------- | ------- | ----------- | --------------------- |
| `id`             | INTEGER | PRIMARY KEY | Auto-increment        |
| `address`        | TEXT    | NOT NULL    | Recipient address     |
| `contact_name`   | TEXT    | —           | Resolved contact name |
| `body`           | TEXT    | NOT NULL    | Message body          |
| `date`           | INTEGER | NOT NULL    | Timestamp             |
| `service_center` | TEXT    | —           | Service center        |
| `created_at`     | INTEGER | NOT NULL    | When inserted         |
| `updated_at`     | INTEGER | NOT NULL    | Last modification     |

**Indexes**: `idx_sent_address`, `idx_sent_date`

### `guardians` — Trusted Contacts

| Column       | Type    | Constraint       | Description            |
| ------------ | ------- | ---------------- | ---------------------- |
| `id`         | INTEGER | PRIMARY KEY      | Auto-increment         |
| `name`       | TEXT    | NOT NULL         | Guardian display name  |
| `phone`      | TEXT    | NOT NULL, UNIQUE | Phone number (unique)  |
| `created_at` | INTEGER | NOT NULL         | When added as guardian |

### Statistics Query

The `getStats()` method returns these counts in one SQLite query.

```dart
{
  'total': <sms table count>,
  'unread': <unread table count>,
  'read': <read table count>,
  'sent': <sent table count>,
  'unchecked': <unread + read WHERE threat_score IS NULL>,
  'safe': <unread + read WHERE threat_score < 0.30>,
  'uncertain': <unread + read WHERE threat_score >= 0.30 AND < 0.50>,
  'suspicious': <unread + read WHERE threat_score >= 0.50 AND < 0.70>,
  'scam': <unread + read WHERE threat_score >= 0.70>,
}
```

---

## Database Migrations

The database uses versioned migrations to evolve the schema:

### Version 1 → Version 2

**Change**: Added the `guardians` table.

```sql
CREATE TABLE guardians (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  phone TEXT NOT NULL UNIQUE,
  created_at INTEGER NOT NULL
)
```

### Version 2 → Version 3

**Change**: Added the `decision` column to the `unread` table.

```sql
ALTER TABLE unread ADD COLUMN decision TEXT
```

This column enables tracking user actions on notifications (safe / dismissed / reported).

---

### Version 3 → Version 4

Both received-message tables gain a category column. Existing scores are queued for a fresh scan. Dismissed and reported decisions are preserved.

### Version 4 → Version 5

The `read` table gains a `decision` column. A sync moves messages between Read and Unread when their status changes on the device, carrying over their score, category and any prior decision.

## Performance Optimizations

### Batch Database Inserts

The importer reads inbox and sent IDs separately, then fetches message bodies in groups of 250. SQLite commits the raw and mailbox records for each group together. A retry can resume by syncing again, and each mailbox displays 25 messages per page.

### Inbox refresh

Scan completions and incoming messages coalesce into one refresh per second. The active mailbox queries a bounded SQLite page ordered by timestamp and row ID. Count and rows come from the same transaction.

<details>
<summary>v1.0.0 reference · Dashboard refresh and debounce implementation</summary>

### Debounced UI Refresh

The home page uses a throttled refresh mechanism to avoid excessive database queries during rapid processing:

```dart
void _debouncedRefreshData() {
  const cooldown = Duration(seconds: 2);

  // If enough time has passed, fire immediately
  if (_lastRefreshTime == null || now.difference(_lastRefreshTime!) >= cooldown) {
    _lastRefreshTime = now;
    _refreshData();
    return;
  }

  // Otherwise, schedule one trailing refresh
  if (!_refreshScheduled) {
    _refreshScheduled = true;
    _refreshDebounceTimer = Timer(remaining, () {
      _refreshScheduled = false;
      _lastRefreshTime = DateTime.now();
      _refreshData();
    });
  }
}
```

This ensures:

- The first callback triggers an immediate refresh
- Subsequent callbacks within 2 seconds are batched
- A trailing refresh fires at the end of the cooldown

</details>

### In-Memory Contact Lookup

Instead of querying contacts on every SMS, the `ContactsService` loads all contacts into a `Map<String, String>` on startup. Lookups are O(1) hash-map checks with O(n) variant generation per query (n ≈ 5-7 variants).

### LIFO Processing with Rate Limiting

The LIFO stack ensures recently arrived messages are processed first (most relevant to the user), while rate limiting prevents CPU saturation:

- 50ms between incoming messages (near real-time)
- 150ms between unread messages (moderate pace)
- 400ms between read messages (background scanning)

### Tensor Cleanup

The detector disposes input and output tensors in a `finally` block after each inference.

## Privacy & Security

### On-Device Processing

- All AI inference runs locally using ONNX Runtime
- No SMS data is sent to any server or cloud service
- No analytics, telemetry, or crash reporting
- The release build can scan offline. Flutter uses network access for debug tooling.

### Data Storage

- All data stored in a local SQLite database on the device
- Database file: `silverguard.db` in the app's private data directory
- Only accessible by SilverGuard (Android's sandboxed storage)
- Cleared when the app is uninstalled

### SMS Permissions

- `READ_SMS`: Read-only access to device SMS inbox
- `RECEIVE_SMS`: Passive listener; does not modify or delete any SMS
- `SEND_SMS`: Only used to send guardian alerts; never sends unsolicited messages
- Classification uses local message content. The incoming SMS handlers also write sender and message text to device logs.

### Contact Access

- `READ_CONTACTS`: Read-only access, no modifications
- The contact lookup cache uses phone numbers and display names in memory.
- SQLite stores resolved contact names with messages and saves the names and numbers of configured guardians.

### Guardian Alerts

- SMS alerts are sent silently using the system's `Telephony` API
- Alert content is limited to a 100-character preview of the scam message
- The preview may contain personal details from the original SMS. Tapping **Report** sends it to every configured guardian.

---

## Build Configuration

### Android App Build (`android/app/build.gradle.kts`)

```kotlin
android {
    namespace = "com.wholetuscook.silverguard"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.wholetuscook.silverguard"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
```

**Key Points**:

- **Java 17** required for modern Android Gradle plugins
- **Core Library Desugaring** enabled for using Java 8+ APIs on older Android versions
- **Application ID**: `com.wholetuscook.silverguard`
- Lint errors set to non-fatal (`abortOnError = false`)

### Asset Declaration

Flutter bundles `assets/ml/silverguard_fasttext_fusion.onnx` explicitly. Android identifies the app as `com.wholetuscook.silverguard`. Users switching from the earlier package must grant permissions, sync SMS and configure guardians in the new install.

## Configuration

| Setting                         | Values                                                                      | Description                                                                                                                            |
| ------------------------------- | --------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------- |
| **Notification Check Interval** | 5, 10, 15, 30, 60 min (default: `30`)                                       | How often periodic re-checks run for pending scam alerts; persisted in `SharedPreferences` under `notification_check_interval_minutes` |
| **Threat Score Thresholds**     | Safe `< 0.30`, Uncertain `0.30–0.49`, Suspicious `0.50–0.69`, Scam `≥ 0.70` | Determines badge color and whether a notification is triggered                                                                         |
| **Application ID**              | `com.wholetuscook.silverguard`                                                   | Set in `android/app/build.gradle.kts`                                                    |
| **Model Assets Path**           | `assets/ml/`                                                                | Contains the self-contained fastText graph                                                            |

---

## Known Limitations

| Limitation               | Description                                                                     |
| ------------------------ | ------------------------------------------------------------------------------- |
| **Android Only**         | iOS does not allow third-party apps to read or intercept SMS                    |
| **Physical Device**      | SMS APIs require a real device; emulators cannot receive real SMS               |
| **Model Size**           | Bundled ONNX model is about 15.4 MB                         |
| **No Cloud Sync**        | All data stays on the device; no backup or sync mechanism                       |
| **Single Device**        | No cross-device data sharing or migration                                       |
| **Background Limits**    | Android may kill background SMS listener on battery-optimized devices           |
| **No OTA Model Updates** | Model cannot be updated without rebuilding and reinstalling the app             |
| **Large Inbox Latency**  | Devices with 10,000+ SMS may experience slow initial import                     |
| **No Whitelisting**      | Cannot manually mark senders as safe to skip AI scanning                        |

---

## Troubleshooting

### Flutter finds multiple devices

Run `flutter devices`, then use `flutter run -d DEVICE_ID` with the Android device ID. Wireless IDs can change between connections. The project selects JDK 17 through `android/gradle/gradle-daemon-jvm.properties`.

### "Monitoring unavailable"

Tap **Retry**. For development builds, check that the tracked ONNX file is present in `assets/ml/` and rebuild the APK.

### "Permissions denied"

- **Cause**: One or more required permissions were not granted
- **Fix**:
  1. Go to Android Settings → Apps → SilverGuard → Permissions
  2. Enable SMS, Phone, Contacts, and Notifications
  3. Restart the app

### "SMS not being detected in background"

- **Cause**: Android battery optimization is killing the background listener
- **Fix**:
  1. Go to Android Settings → Battery → SilverGuard
  2. Set battery optimization to "Unrestricted" or "Don't optimize"
  3. Ensure the app is not force-stopped
  4. On some manufacturers (Xiaomi, Huawei, Samsung), add SilverGuard to the "Auto-start" whitelist

### "No notifications appearing"

- **Cause**: Notification permission not granted or channel muted
- **Fix**:
  1. On Android 13+, ensure `POST_NOTIFICATIONS` permission is granted
  2. Go to Android Settings → Apps → SilverGuard → Notifications
  3. Ensure the "Scam Alerts" channel is enabled and not set to silent
  4. Check that Do Not Disturb mode is not blocking alerts

### "Guardian alert not sent"

- **Cause**: No guardians configured, SEND_SMS permission denied, or invalid phone number
- **Fix**:
  1. Open Settings in the app and verify at least one guardian is added
  2. Ensure SEND_SMS permission is granted
  3. Check that the guardian phone number is valid and reachable
  4. On dual-SIM devices, ensure the active SIM can send SMS

### Why is the received count lower than expected?

Builds using `flutter_sms_inbox` 1.0.5 could stop after 200 records across all mailboxes. Sent messages took the first slots. In v2, tap **Sync SMS** and wait for the completion message. **Total SMS** includes sent messages, **Received** counts Read and Unread together, and **Analyzed** increases as scanning finishes. MMS and RCS conversations fall outside the SMS import.

### "Sync SMS takes too long"

The importer saves groups of 250 messages. If a sync is interrupted, tap **Sync SMS** again. Existing entries are matched by address, timestamp and body, and changes to read status are applied in the same transaction.

### "App crashes on startup"

- **Possible Causes**: Corrupted database, missing assets, or permission issues
- **Fix**:
  1. Clear app data: Android Settings → Apps → SilverGuard → Storage → Clear Data
  2. Reinstall the app
  3. Ensure all assets are present in `assets/ml/`
  4. Check `flutter doctor` for SDK issues

### "Contact names not showing"

- **Cause**: `READ_CONTACTS` permission denied or contacts not loaded
- **Fix**:
  1. Grant contacts permission
  2. Restart the app (contacts are loaded on initialization)
  3. Tap "Sync SMS" to reimport with contact names

---

## Contributing

Contributions are welcome! Please feel free to submit pull requests or open issues for bugs and feature requests.

### Getting Started

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

### Development Guidelines

- Follow Dart style guide and `flutter_lints` rules
- Run `flutter analyze` before submitting PRs
- Test on a physical device (SMS APIs don't work on emulators)
- Do not commit the ONNX model file to the repository
- Keep services as singletons with the `ServiceName.instance` pattern

### Areas for Contribution

- Multi-language SMS support (Hindi, Spanish, etc.)
- Sender whitelisting / blacklisting
- SMS history export (CSV/JSON)
- Statistics dashboard with charts
- Automated testing suite
- App icon and splash screen design
- Play Store listing preparation

---

## License

This project is open source and available under the [MIT License](LICENSE).

---

Made with ❤️ by [Tanishq Mudaliar](https://github.com/tanishqmudaliar)

**Protecting seniors from SMS scams — one message at a time. 🛡️**
