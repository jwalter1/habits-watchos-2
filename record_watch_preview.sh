#!/usr/bin/env bash
set -euo pipefail

WATCH_UDID="DC389A6B-029F-4971-8CA3-DE747FBCB5D7"
OUT_DIR="$HOME/Desktop"
OUT_FILE="$OUT_DIR/habits-watch-app-preview.mov"

echo "Booting watch simulator..."
xcrun simctl boot "$WATCH_UDID" || true
open -a Simulator

echo "Waiting for simulator to be ready..."
xcrun simctl bootstatus "$WATCH_UDID" -b

echo "Starting screen recording (30s) to: $OUT_FILE"
rm -f "$OUT_FILE"
(xcrun simctl io "$WATCH_UDID" recordVideo "$OUT_FILE" >/dev/null 2>&1 &) 
REC_PID=$!

sleep 30
kill "$REC_PID" >/dev/null 2>&1 || true
sleep 1

if [[ -f "$OUT_FILE" ]]; then
  echo "Preview saved: $OUT_FILE"
else
  echo "Recording did not produce output file."
  exit 1
fi
