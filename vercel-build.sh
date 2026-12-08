#!/usr/bin/env bash
set -euo pipefail

FLUTTER_VERSION="3.50.0"
FLUTTER_DIR="${HOME}/flutter-${FLUTTER_VERSION}"

if [ ! -x "${FLUTTER_DIR}/bin/flutter" ]; then
  echo "==> Installing Flutter SDK ${FLUTTER_VERSION} (stable)..."
  rm -rf "${FLUTTER_DIR}"
  git clone --depth 1 --branch "${FLUTTER_VERSION}" https://github.com/flutter/flutter.git "${FLUTTER_DIR}"
fi

export PATH="${FLUTTER_DIR}/bin:${PATH}"
git config --global --add safe.directory "${FLUTTER_DIR}" || true

flutter --version
flutter config --enable-web --no-analytics
flutter pub get

DART_DEFINES=()
if [ -n "${SUPABASE_URL:-}" ]; then
  DART_DEFINES+=("--dart-define=SUPABASE_URL=${SUPABASE_URL}")
fi
if [ -n "${SUPABASE_PUBLISHABLE_KEY:-}" ]; then
  DART_DEFINES+=("--dart-define=SUPABASE_PUBLISHABLE_KEY=${SUPABASE_PUBLISHABLE_KEY}")
fi
if [ -n "${SUPABASE_ANON_KEY:-}" ]; then
  DART_DEFINES+=("--dart-define=SUPABASE_ANON_KEY=${SUPABASE_ANON_KEY}")
fi
if [ -n "${ML_API_URL:-}" ]; then
  DART_DEFINES+=("--dart-define=ML_API_URL=${ML_API_URL}")
fi
if [ -n "${AI_API_URL:-}" ]; then
  DART_DEFINES+=("--dart-define=AI_API_URL=${AI_API_URL}")
fi

echo "==> Building Flutter Web release..."
flutter build web --release "${DART_DEFINES[@]}"

if [ ! -f "build/web/index.html" ]; then
  echo "Error: build/web/index.html was not generated."
  exit 1
fi

echo "==> Flutter Web build ready at build/web"
