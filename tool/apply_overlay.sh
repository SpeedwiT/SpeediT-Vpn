#!/usr/bin/env bash
# Applied in CI after `flutter create .` regenerates the android/ and windows/ runners.
# Keeps the Flutter template (version-matched) and only patches what KARA needs:
# app label, permissions (manifest), applicationId and minSdk (Gradle).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# --- Android manifest: our permissions + label ---
if [ -d android/app/src/main ]; then
  cp tool/overlay/android/AndroidManifest.xml android/app/src/main/AndroidManifest.xml
  echo "[overlay] AndroidManifest.xml installed"
  # notification icon (a valid monochrome drawable; the adaptive launcher icon
  # cannot be used for the VPN foreground-service notification)
  mkdir -p android/app/src/main/res/drawable
  cp tool/overlay/android/res/drawable/ic_stat_kara.xml android/app/src/main/res/drawable/ic_stat_kara.xml
  echo "[overlay] notification icon installed"

  # The launcher icon: the KARA badge and the adaptive-icon foreground, in every
  # density plus the anydpi-v26 XML the system uses for Android 8+.
  if [ -d tool/overlay/android/res ]; then
    cp -R tool/overlay/android/res/. android/app/src/main/res/
    echo "[overlay] launcher icon installed"
  fi
fi

# --- Gradle: applicationId + minSdk (supports Kotlin DSL and Groovy) ---
patch_gradle() {
  local f="$1"
  [ -f "$f" ] || return 0
  # NOTE: BSD sed (macOS) has no `\s` — it must be `[[:space:]]`, or the whole
  # patch silently no-ops on a developer's Mac while working on the Linux CI.
  # applicationId -> app.kara.kara
  sed -i -E 's/applicationId[[:space:]]*=[[:space:]]*"[^"]*"/applicationId = "app.kara.kara"/' "$f"
  sed -i -E 's/applicationId[[:space:]]+"[^"]*"/applicationId "app.kara.kara"/' "$f"
  # minSdk -> 24 (flutter_v2ray / mobile_scanner safe floor)
  sed -i -E 's/minSdk[[:space:]]*=[[:space:]]*flutter\.minSdkVersion/minSdk = 24/' "$f"
  sed -i -E 's/minSdkVersion[[:space:]]+flutter\.minSdkVersion/minSdkVersion 24/' "$f"
  sed -i -E 's/minSdk[[:space:]]*=[[:space:]]*[0-9]+/minSdk = 24/' "$f"
  # targetSdk -> 33 (Android 14/15 foreground-service + notification rules kill the
  # VPN service on targetSdk 34+; flutter_v2ray's service is tuned for <=33)
  sed -i -E 's/targetSdk[[:space:]]*=[[:space:]]*flutter\.targetSdkVersion/targetSdk = 33/' "$f"
  sed -i -E 's/targetSdkVersion[[:space:]]+flutter\.targetSdkVersion/targetSdkVersion 33/' "$f"
  sed -i -E 's/targetSdk[[:space:]]*=[[:space:]]*[0-9]+/targetSdk = 33/' "$f"
  # useLegacyPackaging = true: flutter_v2ray 2.0.0 bundles a tun2socks native
  # executable that must be extracted to the filesystem (not kept compressed inside
  # the APK) so the VPN service can launch it with ProcessBuilder. Without this,
  # full VPN (TUN) mode silently fails while proxy-only mode still works because
  # proxy mode never starts tun2socks.
  # Only inject once — idempotent on re-runs.
  if ! grep -q 'useLegacyPackaging' "$f"; then
    # Insert a packaging block before `buildTypes {` (always inside android { }
    # in Flutter-generated Gradle files). python3 is portable across macOS+Linux.
    python3 - "$f" << 'PYEOF'
import sys
path = sys.argv[1]
content = open(path).read()
marker = 'buildTypes {'
if marker in content:
    snippet = (
        '    packaging {\n'
        '        jniLibs { useLegacyPackaging = true }\n'
        '    }\n'
        '    '
    )
    content = content.replace(marker, snippet + marker, 1)
    open(path, 'w').write(content)
PYEOF
    echo "[overlay] added useLegacyPackaging to $f"
  fi
  echo "[overlay] patched $f"
}
patch_gradle android/app/build.gradle.kts
patch_gradle android/app/build.gradle

# --- Google Sign-In -------------------------------------------------------
# google_sign_in on Android needs an OAuth "web" client id to mint an id-token.
# It is read from the `default_web_client_id` string resource that the
# google-services Gradle plugin generates from google-services.json.
#
# If a google-services.json is present in the project root it is copied into
# the android/ app module and the plugin is enabled; otherwise the app is
# built without Google Sign-In (the button then reports a clear error).
if [ -f google-services.json ]; then
  cp google-services.json android/app/google-services.json
  echo "[overlay] google-services.json installed"

  python3 - android/app/build.gradle.kts << 'PYEOF'
import sys
path = sys.argv[1]
content = open(path).read()
if 'com.google.gms.google-services' not in content:
    plugin_block = """plugins {
    id "com.google.gms.google-services"
}
"""
    content = content.replace('plugins {', plugin_block, 1)
    open(path, 'w').write(content)
    print("[overlay] enabled google-services plugin")
PYEOF

  python3 - android/app/build.gradle << 'PYEOF'
import sys
path = sys.argv[1]
content = open(path).read()
if 'com.google.gms.google-services' not in content:
    content = content.replace('apply plugin:', 'apply plugin: "com.google.gms.google-services"\napply plugin:', 1)
    open(path, 'w').write(content)
    print("[overlay] enabled google-services plugin")
PYEOF
else
  echo "[overlay] google-services.json not found — Google Sign-In will be disabled in this build"
fi

echo "[overlay] done"
