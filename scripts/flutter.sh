#!/usr/bin/env bash
set -euo pipefail
project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ -n "${FLUTTER_BIN:-}" ]]; then
  flutter_bin="$FLUTTER_BIN"
elif command -v flutter >/dev/null 2>&1; then
  flutter_bin="$(command -v flutter)"
elif [[ -x "$HOME/araclar/development/flutter/bin/flutter" ]]; then
  flutter_bin="$HOME/araclar/development/flutter/bin/flutter"
else
  flutter_bin="$HOME/.local/share/berilyon-tools/flutter/bin/flutter"
fi
if [[ ! -x "$flutter_bin" ]]; then
  echo 'Flutter SDK bulunamadı. apps/flutter/.flutter-version sürümünü kur veya FLUTTER_BIN ayarla.' >&2
  exit 1
fi
cd -- "$project_root/apps/flutter"
if [[ "${1:-}" == build && "${2:-}" == web && -d .dart_tool/flutter_build ]]; then
  # Flutter 3.44's web entrypoint target does not track plugin metadata as an
  # input. Regenerate only that cached target so new plugins are registered.
  find .dart_tool/flutter_build -name web_entrypoint.stamp -type f -delete
fi
exec "$flutter_bin" "$@"
