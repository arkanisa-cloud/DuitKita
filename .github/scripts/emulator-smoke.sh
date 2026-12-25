#!/usr/bin/env bash
# Smoke test: pasang APK debug di emulator, buka aplikasi, tunggu layar
# Login benar-benar tampil, lalu ambil screenshot sebagai bukti.
set -u

adb install -r app-debug.apk || exit 1
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0
# Pixel Launcher kadang ANR dan menutupi layar aplikasi di emulator CI.
adb shell am force-stop com.google.android.apps.nexuslauncher || true
adb shell am start -n com.example.duitkita/.MainActivity

found=0
for i in $(seq 1 24); do
  sleep 5
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true
  ui=$(adb shell cat /sdcard/ui.xml 2>/dev/null || true)
  if echo "$ui" | grep -q "isn't responding"; then
    adb shell am force-stop com.google.android.apps.nexuslauncher || true
    adb shell input keyevent 4 || true
  fi
  if echo "$ui" | grep -q "Buat keluarga baru"; then
    echo "Layar Login DuitKita tampil setelah $((i * 5)) detik"
    found=1
    break
  fi
done

adb exec-out screencap -p > screenshot-emulator.png
adb logcat -d > logcat-emulator.txt
adb shell pidof com.example.duitkita || exit 1

if [ "$found" != "1" ]; then
  echo "::error::Layar Login DuitKita tidak tampil dalam 120 detik"
  exit 1
fi
