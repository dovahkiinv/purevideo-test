#!/usr/bin/env bash
set -euo pipefail

PACKAGE="io.github.majusss.purevideo"
OUT_DIR="${1:-results/android-tv-$(date +%Y%m%d-%H%M%S)}"
mkdir -p "$OUT_DIR"

ADB=(adb)
if [[ -n "${ANDROID_SERIAL:-}" ]]; then
  ADB+=( -s "$ANDROID_SERIAL" )
fi

if ! "${ADB[@]}" get-state >/dev/null 2>&1; then
  echo "Brak urządzenia ADB. Ustaw ANDROID_SERIAL, jeśli podłączono więcej niż jedno." >&2
  exit 1
fi

{
  echo "Package: $PACKAGE"
  echo "Serial: $("${ADB[@]}" get-serialno 2>/dev/null)"
  echo "Model: $("${ADB[@]}" shell getprop ro.product.model | tr -d '\r')"
  echo "Manufacturer: $("${ADB[@]}" shell getprop ro.product.manufacturer | tr -d '\r')"
  echo "Android API: $("${ADB[@]}" shell getprop ro.build.version.sdk | tr -d '\r')"
  echo "Build: $("${ADB[@]}" shell getprop ro.build.version.release | tr -d '\r')"
  echo "Display size: $("${ADB[@]}" shell wm size | tr -d '\r' | tail -n 1)"
  echo "Display density: $("${ADB[@]}" shell wm density | tr -d '\r' | tail -n 1)"
  "${ADB[@]}" shell cat /proc/meminfo | tr -d '\r' | grep -m1 '^MemTotal:' || true
} | tee "$OUT_DIR/device.txt"

if ! "${ADB[@]}" shell pidof "$PACKAGE" >/dev/null 2>&1; then
  echo "Aplikacja nie działa. Uruchom PureVideo i ustaw fokus na plakacie w Home." >&2
  exit 1
fi

"${ADB[@]}" shell dumpsys gfxinfo "$PACKAGE" reset >/dev/null 2>&1 || true
read -r -p "Fokus ustawiony na karcie w Home? Naciśnij Enter, aby wysłać serię lewo/prawo... " _

"${ADB[@]}" shell 'for i in $(seq 1 30); do input keyevent 22; sleep 0.10; done; for i in $(seq 1 30); do input keyevent 21; sleep 0.10; done'
sleep 1

"${ADB[@]}" shell dumpsys gfxinfo "$PACKAGE" framestats > "$OUT_DIR/gfxinfo-framestats.txt" 2>&1 || true
"${ADB[@]}" shell dumpsys gfxinfo "$PACKAGE" > "$OUT_DIR/gfxinfo.txt" 2>&1 || true
"${ADB[@]}" shell dumpsys meminfo "$PACKAGE" > "$OUT_DIR/meminfo.txt" 2>&1 || true
"${ADB[@]}" shell dumpsys cpuinfo | tr -d '\r' | grep -F "$PACKAGE" > "$OUT_DIR/cpuinfo.txt" || true
"${ADB[@]}" logcat -d -s flutter > "$OUT_DIR/flutter-logcat.txt" 2>&1 || true

echo "Zapisano pomiary w: $OUT_DIR"
echo "Najpierw sprawdź device.txt i TV profile (sdk=28, lite=true), potem klatki w gfxinfo/DevTools."
