#!/usr/bin/env bash
set -euo pipefail

PKG="${1:-com.oussemanaffeti.adhan}"
DEVICE_SERIAL="${2:-}"
ADB_BIN="${ADB_BIN:-adb}"

if ! command -v "$ADB_BIN" >/dev/null 2>&1; then
  default_adb="$HOME/Library/Android/sdk/platform-tools/adb"
  if [[ -x "$default_adb" ]]; then
    ADB_BIN="$default_adb"
  else
    echo "adb غير موجود."
    exit 1
  fi
fi

adb_cmd=("$ADB_BIN")
if [[ -n "$DEVICE_SERIAL" ]]; then
  adb_cmd+=("-s" "$DEVICE_SERIAL")
fi

echo "== Device =="
"$ADB_BIN" devices
"${adb_cmd[@]}" wait-for-device

echo "== Apply battery relax for $PKG =="
"${adb_cmd[@]}" shell dumpsys deviceidle whitelist +"$PKG" || true
"${adb_cmd[@]}" shell cmd appops set "$PKG" RUN_ANY_IN_BACKGROUND allow || true
"${adb_cmd[@]}" shell cmd appops set "$PKG" RUN_IN_BACKGROUND allow || true
"${adb_cmd[@]}" shell cmd appops set "$PKG" WAKE_LOCK allow || true

echo
echo "== Open settings pages (MIUI may still require manual confirm) =="
"${adb_cmd[@]}" shell am start -a android.settings.IGNORE_BATTERY_OPTIMIZATION_SETTINGS || true
"${adb_cmd[@]}" shell am start -a android.settings.APPLICATION_DETAILS_SETTINGS -d "package:$PKG" || true

echo
echo "تم. جرّب الآن اختبار الإشعار من التطبيق."
