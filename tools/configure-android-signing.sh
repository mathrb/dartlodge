#!/usr/bin/env bash
# Configure Android release signing for CI builds.
#
# Reads keystore + passwords from environment variables (populated from
# GitHub Actions secrets) and writes android/app/release.keystore and
# android/key.properties, both gitignored. android/app/build.gradle.kts signs
# the release build with them when key.properties exists. Idempotent: safe to
# re-run.
#
# Required env vars:
#   ANDROID_KEYSTORE_BASE64    base64-encoded release.keystore (no newlines)
#   ANDROID_KEYSTORE_PASSWORD  store password
#   ANDROID_KEY_ALIAS          key alias inside the keystore
#   ANDROID_KEY_PASSWORD       key password
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

: "${ANDROID_KEYSTORE_BASE64:?ANDROID_KEYSTORE_BASE64 must be set}"
: "${ANDROID_KEYSTORE_PASSWORD:?ANDROID_KEYSTORE_PASSWORD must be set}"
: "${ANDROID_KEY_ALIAS:?ANDROID_KEY_ALIAS must be set}"
: "${ANDROID_KEY_PASSWORD:?ANDROID_KEY_PASSWORD must be set}"

KEYSTORE_PATH="android/app/release.keystore"
KEY_PROPERTIES="android/key.properties"

echo "$ANDROID_KEYSTORE_BASE64" | base64 -d > "$KEYSTORE_PATH"
chmod 600 "$KEYSTORE_PATH"

cat > "$KEY_PROPERTIES" <<EOF
storePassword=${ANDROID_KEYSTORE_PASSWORD}
keyPassword=${ANDROID_KEY_PASSWORD}
keyAlias=${ANDROID_KEY_ALIAS}
storeFile=release.keystore
EOF
chmod 600 "$KEY_PROPERTIES"

echo "android release signing configured (keystore=$KEYSTORE_PATH, properties=$KEY_PROPERTIES)"
