#!/bin/bash
# Construit Digilist, l'installe dans /Applications et la lance. Relancer pour mettre à jour : les tâches sont conservées.
set -euo pipefail
cd "$(dirname "$0")/.."

DESTINATION="/Applications/Digilist.app"
NOUVELLE="/Applications/.Digilist-nouvelle.app"

scripts/construire.sh
rm -rf "$NOUVELLE"
ditto dist/Digilist.app "$NOUVELLE"

pkill -U "$(id -u)" -x Digilist || true
for _ in $(seq 100); do
  pgrep -U "$(id -u)" -x Digilist >/dev/null || break
  sleep 0.1
done
if pgrep -U "$(id -u)" -x Digilist >/dev/null; then
  rm -rf "$NOUVELLE"
  echo "Digilist ne s'arrête pas. Quitter l'app, puis relancer ce script." >&2
  exit 1
fi

rm -rf "$DESTINATION"
mv "$NOUVELLE" "$DESTINATION"
open "$DESTINATION"
echo "Installé : $DESTINATION"
