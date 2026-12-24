#!/usr/bin/env bash
# Run a build command and retry it, after a real wait, only when it failed on a
# transient dependency-download error.
#
# Maven Central rate-limits shared CI runners (HTTP 429). `flutter build`
# retries Gradle after 100 ms, which hits the same limit again. Any other
# failure (compilation, signing...) is returned at once, never retried.
#
# Usage: tools/retry-on-network-error.sh <command> [args...]
# Env:   RETRY_DELAYS  seconds before each retry (default "30 90")
set -uo pipefail

if [ $# -eq 0 ]; then
  echo "usage: $0 <command> [args...]" >&2
  exit 2
fi

NETWORK_ERROR='Received status code (429|50[0234]) from server|(Read|Connect|Connection) timed out|Connection reset'

log="$(mktemp)"
trap 'rm -f "$log"' EXIT

for delay in ${RETRY_DELAYS-30 90} ''; do
  "$@" 2>&1 | tee "$log"
  status=${PIPESTATUS[0]}

  if [ "$status" -eq 0 ] || ! grep -qE "$NETWORK_ERROR" "$log"; then
    exit "$status"
  fi
  if [ -n "$delay" ]; then
    echo "::warning::Dependency download failed (transient network error), retrying in ${delay}s"
    sleep "$delay"
  fi
done

echo "::error::Dependency downloads still failing after all retries"
exit "$status"
