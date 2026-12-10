#!/bin/bash
# Runs every tests/t_*.gd headless and prints the pass/fail lines.
#   GODOT=/path/to/godot tests/run_tests.sh          (default: "godot" from PATH)
#   tests/run_tests.sh t_save t_settings             (only some tests)
# Exit code 0 = everything passed. Needs Godot 4.3+. Run it from anywhere.
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path . --import >/dev/null 2>&1
if [ $# -gt 0 ]; then TESTS="$*"; else TESTS=$(ls tests/t_*.gd | sed 's|tests/||; s|\.gd||'); fi
bad=0
for t in $TESTS; do
  echo "== $t"
  out=$(timeout 600 "$GODOT" --headless --path . --fixed-fps 60 --script "res://tests/$t.gd" 2>&1)
  echo "$out" | grep -E "^ok|^FAIL|^RESULT|SCRIPT ERROR|Parse Error"
  if echo "$out" | grep -qE "^FAIL|SCRIPT ERROR|Parse Error"; then bad=1; fi
  if echo "$out" | grep -E "^RESULT .* (failures|checks failed)" | grep -qvE " 0 (failures|of [0-9]+ direction checks failed)"; then bad=1; fi
done
[ $bad -eq 0 ] && echo "ALL TESTS PASSED" || echo "SOME TESTS FAILED"
exit $bad
