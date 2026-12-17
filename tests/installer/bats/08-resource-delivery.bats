#!/usr/bin/env bats
@test "delivery wave: portable resources, parallel parity, reviewed apply and owned sync" {
  local root
  root="$(cd "$(dirname "$BATS_TEST_FILENAME")/../../.." && pwd)"
  # The fixture replaces HOME. Keep the runner's PyYAML importable even
  # when pip installed it in the original user's site-packages directory.
  local yaml_root
  yaml_root="$(python3 -c 'import pathlib, yaml; print(pathlib.Path(yaml.__file__).resolve().parents[1])')"
  export PYTHONPATH="$yaml_root${PYTHONPATH:+:$PYTHONPATH}"
  run python3 -B "$root/tests/installer/test_resource_delivery.py"
  if [[ "$status" -ne 0 ]]; then printf '%s\n' "$output" >&2; fi
  [ "$status" -eq 0 ]
}
