#!/usr/bin/env bash
set -euo pipefail

PKG="${1:-com.oussemanaffeti.adhan}"
ADB_BIN="${ADB_BIN:-adb}"
DEVICE_SERIAL="${2:-}"

if ! command -v "$ADB_BIN" >/dev/null 2>&1; then
  default_adb="$HOME/Library/Android/sdk/platform-tools/adb"
  if [[ -x "$default_adb" ]]; then
    ADB_BIN="$default_adb"
  else
    echo "adb غير موجود في PATH."
    echo "جرّب:"
    echo "  export ADB_BIN=\$HOME/Library/Android/sdk/platform-tools/adb"
    exit 1
  fi
fi

devices=()
while IFS= read -r line; do
  [[ -n "$line" ]] && devices+=("$line")
done <<EOF
$("$ADB_BIN" devices | awk 'NR>1 && $2=="device" {print $1}')
EOF

if [[ -z "$DEVICE_SERIAL" && "${#devices[@]}" -gt 1 ]]; then
  echo "أكثر من جهاز متصل. مرّر serial كوسيط ثاني."
  echo "مثال:"
  echo "  ./scripts/android_notification_diagnose.sh $PKG ${devices[0]}"
  exit 1
fi
if [[ -z "$DEVICE_SERIAL" && "${#devices[@]}" -eq 1 ]]; then
  DEVICE_SERIAL="${devices[0]}"
fi

adb_cmd=("$ADB_BIN")
if [[ -n "$DEVICE_SERIAL" ]]; then
  adb_cmd+=("-s" "$DEVICE_SERIAL")
fi

echo "== ADB Devices =="
"$ADB_BIN" devices
"${adb_cmd[@]}" wait-for-device

echo
echo "== Package Check: $PKG =="
if ! "${adb_cmd[@]}" shell pm list packages "$PKG" | grep -q "$PKG"; then
  echo "التطبيق غير مثبت على الجهاز."
  exit 1
fi
echo "Package موجود."

echo
echo "== AppOps: POST_NOTIFICATION =="
"${adb_cmd[@]}" shell cmd appops get "$PKG" POST_NOTIFICATION || true

echo
echo "== AppOps: SCHEDULE_EXACT_ALARM =="
"${adb_cmd[@]}" shell cmd appops get "$PKG" SCHEDULE_EXACT_ALARM || true

echo
echo "== Runtime Permissions (snippet) =="
"${adb_cmd[@]}" shell dumpsys package "$PKG" \
  | sed -n '/runtime permissions:/,/install permissions:/p' \
  | sed -n '1,140p' || true

echo
echo "== Notification Channels (search) =="
tmp_notif="$(mktemp)"
"${adb_cmd[@]}" shell dumpsys notification --noredact >"$tmp_notif" || true
grep -n "$PKG" "$tmp_notif" | head -n 20 || true
grep -n "adhan_prayer_channel" "$tmp_notif" | head -n 20 || true
rm -f "$tmp_notif"

echo
echo "== AlarmManager entries for package (search) =="
tmp_alarm="$(mktemp)"
"${adb_cmd[@]}" shell dumpsys alarm >"$tmp_alarm" || true
grep -n "$PKG" "$tmp_alarm" | head -n 40 || true
rm -f "$tmp_alarm"

echo
echo "== Optional quick actions =="
echo "فتح إعدادات إشعارات التطبيق:"
echo "${adb_cmd[*]} shell am start -a android.settings.APP_NOTIFICATION_SETTINGS --es android.provider.extra.APP_PACKAGE $PKG"
echo
echo "فتح إعدادات البطارية (MIUI):"
echo "${adb_cmd[*]} shell am start -a android.settings.IGNORE_BATTERY_OPTIMIZATION_SETTINGS"
echo
echo "تشغيل logcat للإشعارات فقط:"
echo "${adb_cmd[*]} logcat | grep -Ei 'flutter_local_notifications|AlarmManager|NotificationService|$PKG'"
