#!/usr/bin/env bash
# Fails when a generated file differs from the committed one, is new or is gone.
# Run it after `dart run build_runner build`.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

stale="$(git status --porcelain --untracked-files=all -- \
  '*.g.dart' '*.freezed.dart' '*.mocks.dart')"
if [[ -z $stale ]]; then
  echo "Generated files are up to date."
  exit 0
fi

echo "::error::Generated files are out of date. Run 'dart run build_runner build' and commit the result."
echo "$stale"
git --no-pager diff -- '*.g.dart' '*.freezed.dart' '*.mocks.dart' | head -n 200
exit 1
