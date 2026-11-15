# Independent Berilyon implementation

This directory is a separate first-party implementation. Do not copy source,
schemas, migrations, assets, tests, or package trees from ../sunucu or the
prototype archive. Never import @backspace/* or link dependencies into that
tree. Describe integration in independent API contracts. Existing UI artwork
and design may be retained according to the user's ownership statement, but
mixed implementation files require a separate provenance review before reuse.

Keep the prototype running. New services use isolated ports and data. Never
publish this tree through the prototype's source archive or update channel.
Third-party dependencies keep their own licenses. Do not claim this document
assigns contributor rights or certifies a legal clean-room process.

## Desktop retirement — 2026-10-29 user decision

Electron desktop is cancelled. Do not restore packages/desktop, Electron
packaging/updater scripts, or its published installer/feed from old worktrees
or backups during routine work. Flutter is the native client target. Keep the
independent API and React reference web available for compatibility tests.
The shared HTTPS service discovery document is still consumed by Flutter.

## Rust API migration — 2026-11-06 user decision

Keep Flutter/Dart UI and the React/TypeScript reference web. The active API and
background workers are Rust under services/api-rust; do not restore the legacy
Node API as the active service during routine changes. Existing PostgreSQL,
Valkey, HTTP, WebSocket and LiveKit contracts remain compatible. The legacy
packages/api tree and base systemd unit are rollback sources only. Apply API
fixes to Rust and run its isolated integration test. Private runtime database
backups, credentials and executables must never be committed.

## Windows baseline — 2026-11-15 user decision

The desktop client supports Windows 11 and newer (minimum build 22000).
Keep the complete offline Unicode emoji palette and its bundled font/license.
See docs/features/EMOJI_PICKER.md for provenance, regeneration and checks.

For direct calls, wait for the recipient's acceptance before creating media
or issuing a media token. Keep group voice-room joining behavior separate.
See docs/features/CALL_LIFECYCLE.md for the state flow and verification.
