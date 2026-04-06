#!/usr/bin/env bash
set -euo pipefail

PACKAGE_NAME="${1:-com.oussemanaffeti.adhan}"
ADB_BIN="${ADB_BIN:-adb}"

if ! command -v "$ADB_BIN" >/dev/null 2>&1; then
  if [ -x "$HOME/Library/Android/sdk/platform-tools/adb" ]; then
    ADB_BIN="$HOME/Library/Android/sdk/platform-tools/adb"
  else
    echo "adb موش موجود في PATH."
    echo "نصيحة: عيّن المسار يدويًا:"
    echo "ADB_BIN=\$HOME/Library/Android/sdk/platform-tools/adb ./scripts/test_notification.sh"
    exit 1
  fi
fi

echo "== Device list =="
"$ADB_BIN" devices

echo ""
echo "== Launch app =="
"$ADB_BIN" shell monkey -p "$PACKAGE_NAME" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1 || true
sleep 2

echo ""
echo "== Notification permission (POST_NOTIFICATION) =="
"$ADB_BIN" shell cmd appops get "$PACKAGE_NAME" POST_NOTIFICATION || true

echo ""
echo "== Scheduled alarms (grep package) =="
if "$ADB_BIN" shell dumpsys alarm | grep -i "$PACKAGE_NAME"; then
  true
else
  echo "ما فمّاش alarms واضحة. افتح التطبيق واعمل تحديث المواقيت ثم عاود السكريبت."
fi

echo ""
echo "== OS test notification (adb) =="
"$ADB_BIN" shell cmd notification post -S bigtext "$PACKAGE_NAME" adhan_test "Adhan" "Test notification from adb"

echo ""
echo "تم اختبار إشعار النظام عبر adb."
