#!/bin/sh
# Her görüntü ayrı süreçte: resim kuyruğu testler arasında taşınmasın.
cd "$(dirname "$0")/../.."
printf '%s\n' "$@" | xargs -P 1 -I{} sh -c 'flutter test tool/shots/vitrin_test.dart --update-goldens --plain-name "{}" 2>&1 | tr "\r" "\n" | grep -E "Error|Exception|lib/|All tests|Some tests" | head -12 | sed "s/^/{}: /"'
