#!/bin/sh
# يجهّز مدخل صوت للـ emulator: كارت صوت وهمي على الهوست + hw.audioInput في إعدادات الـ AVD
set +e
echo "=== audio_input.sh ==="
command -v pulseaudio >/dev/null 2>&1 && pulseaudio --start --exit-idle-time=-1 2>/dev/null
command -v pactl >/dev/null 2>&1 && {
  pactl load-module module-null-sink sink_name=vsink 2>/dev/null
  pactl load-module module-virtual-source source_name=vmicsrc master=vsink.monitor 2>/dev/null
  pactl set-default-source vmicsrc 2>/dev/null
  pactl list short sources 2>/dev/null | head -5
}
CFG=""
for f in "$HOME"/.android/avd/*.avd/config.ini; do
  [ -f "$f" ] && CFG="$f" && break
done
if [ -n "$CFG" ]; then
  sed -i '/hw.audioInput/d;/hw.audioOutput/d' "$CFG"
  printf 'hw.audioInput=yes\nhw.audioOutput=yes\n' >> "$CFG"
  echo "audio cfg: $CFG"
  grep -i audio "$CFG"
else
  echo "no avd config found"
fi
exit 0
