# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.0.0] - 2026-12-15

### Breaking Changes

- Changed the Android application ID from `com.example.silverguard` to `com.wholetuscook.silverguard`. Android installs v2 separately. Grant permissions, run **Sync SMS**, and reconfigure guardians and alert intervals in the new app. The old installation keeps its own scan history and decisions.

### Added

- Added **Messages** and **Overview** navigation, 25-message pages with separate positions for Unread, Read and Sent, and a full message view with sender, time, category and scam probability.
- Added regression tests for fastText inputs and outputs, mailbox navigation, large SMS imports and repeated syncs.

### Changed

- Replaced MobileBERT and WordPiece with a bundled 15.4 MB fastText ONNX model. Character n-grams and 12 message features feed four classes covering legitimate messages, promotions, commercial spam and possible scams.
- Kept the 50% scam probability threshold for alerts on pending unread SMS. Sent messages skip classification.
- Switched SMS imports to `another_telephony` and fetched inbox and sent records separately in batches of 250.
- Updated SQLite through schema versions 4 and 5 to store message categories and retain alert decisions when read status changes.
- Configured Gradle to use JDK 17 for Android builds.

### Fixed

- Removed the 200-message import limit that let sent messages crowd out received SMS.
- Fixed repeat syncs counting a message in both Read and Unread. Each batch now commits the raw records and mailbox updates together.
- Prevented delayed page queries from replacing the current mailbox after a quick switch.

## [1.0.0] - 2026-03-08

### Added

- MIT License for the repository
- Comprehensive README with full documentation: architecture overview, AI/ML pipeline, database schema, threat classification, and troubleshooting guide

### Changed

- Marked as the first stable, publicly documented release

## [0.2.1] - 2026-03-08

### Changed

- Enhanced real-time SMS monitoring for improved data handling
- Improved UI responsiveness with dedicated scroll controllers
- Refined Android build configuration

## [0.2.0] - 2026-03-03

### Added

- Guardian contact management system
- Guardian notification service for alerting trusted contacts on detected scam SMS
- Settings page for managing guardians and app preferences
- SMS sender service for outbound guardian alerts

### Changed

- Extended database schema to support guardian records
- Updated SMS and contacts services to integrate with guardian workflow

## [0.1.0] - 2026-03-01

### Added

- Initial project scaffold (Flutter + Android native project)
- Real-time SMS monitoring service using `another_telephony`
- On-device scam detection engine via ONNX Runtime (MobileBERT model)
- SQLite-backed local database for storing scanned messages
- Background scam processor service for asynchronous message classification
- Contacts service and permission handling
- Model hosting documentation (`MODEL_HOSTING.md`) for the externally hosted ONNX model

[2.0.0]: https://github.com/tanishqmudaliar/SilverGuard/compare/v1.0.0...v2.0.0
[1.0.0]: https://github.com/tanishqmudaliar/SilverGuard/compare/v0.2.1...v1.0.0
[0.2.1]: https://github.com/tanishqmudaliar/SilverGuard/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/tanishqmudaliar/SilverGuard/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/tanishqmudaliar/SilverGuard/releases/tag/v0.1.0
