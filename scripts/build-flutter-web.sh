#!/usr/bin/env bash
set -euo pipefail
project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
version_line="$(sed -n 's/^version: *//p' "$project_root/apps/flutter/pubspec.yaml")"
if [[ ! "$version_line" =~ ^([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)$ ]]; then
  echo 'pubspec.yaml must contain a numeric version and build.' >&2
  exit 1
fi
build_name="${BASH_REMATCH[1]}"
build_number="${BASH_REMATCH[2]}"
flutter_runner="$project_root/scripts/flutter.sh"
bash "$flutter_runner" pub get --enforce-lockfile
bash "$flutter_runner" analyze --no-pub
bash "$flutter_runner" test --no-pub
bash "$flutter_runner" build web --release --no-pub --no-web-resources-cdn \
  --base-href /flutter/ \
  "--dart-define=QUBECORD_BUILD_NAME=$build_name" \
  "--dart-define=QUBECORD_BUILD_NUMBER=$build_number" \
  --dart-define=QUBECORD_UPDATE_CHANNEL=preview
