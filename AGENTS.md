# Independent QubeCord implementation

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
