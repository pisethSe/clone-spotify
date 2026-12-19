#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
for size in 320x568 393x852 430x932; do
  width=${size%x*}
  flutter test --no-pub test/screen_review.dart --reporter expanded \
    --dart-define=WIDTH=$width --dart-define=HEIGHT=${size#*x} \
    --dart-define=CAPTURE=build/review/$width
done
flutter test --no-pub test/screen_review.dart --reporter expanded \
  --dart-define=WIDTH=320 --dart-define=HEIGHT=568 --dart-define=TEXT_PERCENT=175 \
  --dart-define=SAFE_TOP=20 --dart-define=CAPTURE=build/review/320-175
flutter test --no-pub test/screen_review.dart --reporter expanded \
  --dart-define=TEXT_PERCENT=200 --dart-define=SAFE_TOP=59 --dart-define=SAFE_BOTTOM=34 \
  --dart-define=CAPTURE=build/review/393-200
dart run test/check_captures.dart --large-text
