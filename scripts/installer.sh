#!/bin/bash
# Construit Digilist, l'installe dans /Applications et la lance. Relancer pour mettre à jour : les tâches sont conservées.
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/construire.sh
pkill -x Digilist || true
while pgrep -x Digilist >/dev/null; do sleep 0.1; done
rm -rf /Applications/Digilist.app
ditto dist/Digilist.app /Applications/Digilist.app
open /Applications/Digilist.app
echo "Installé : /Applications/Digilist.app"
