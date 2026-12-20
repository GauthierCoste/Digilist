#!/bin/bash
# Tests du noyau, puis recette sur les vraies fenêtres avec des données jetables.
set -euo pipefail
cd "$(dirname "$0")/.."

# Sans Xcode, swift test ne trouve pas seul le module Testing.
OUTILS="$(xcode-select -p)"
CADRES="$OUTILS/Library/Developer/Frameworks"
BIBLIOTHEQUES="$OUTILS/Library/Developer/usr/lib"
OPTIONS=()
if [ -d "$CADRES/Testing.framework" ]; then
  OPTIONS=(-Xswiftc -F"$CADRES" -Xlinker -F"$CADRES" -Xlinker -rpath -Xlinker "$CADRES" -Xlinker -rpath -Xlinker "$BIBLIOTHEQUES")
fi
swift test ${OPTIONS[@]+"${OPTIONS[@]}"}
swift run ${OPTIONS[@]+"${OPTIONS[@]}"} Recette "$@"
