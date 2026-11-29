#!/usr/bin/env bash
# Copies the station list variant over config/stations.yaml in the CI workspace
# and validates it. The change is never committed: the workspace is thrown away
# with the job. Used by the jobs that prove that adding and removing a station
# in config/stations.yaml changes the built app.
#
# Kopiert die Senderlisten-Variante über config/stations.yaml im CI-Arbeits-
# verzeichnis und prüft sie. Nichts davon wird eingecheckt.
#
#   bash tool/ci/apply_station_variant.sh [variant.yaml]
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
variant="${1:-$root/test/fixtures/stations/stations_variant.yaml}"

if [ ! -f "$variant" ]; then
  echo "Variant file not found: $variant" >&2
  exit 1
fi
if ! git -C "$root" diff --quiet -- config/stations.yaml; then
  echo "config/stations.yaml already has local changes; refusing to overwrite." >&2
  exit 1
fi

cp "$variant" "$root/config/stations.yaml"
cd "$root"
dart run tool/check_config.dart config/stations.yaml
echo "Applied $variant to config/stations.yaml (workspace only):"
grep -E '^\s*- kuerzel:' config/stations.yaml
