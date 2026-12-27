#!/bin/bash
# Publica en GitHub la versión de project.godot, con lo que dejó tools/exportar.sh. Queda a la vista de todos.
set -eu
cd "$(dirname "$0")/.."
V="v$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
git diff --quiet HEAD || { echo "Hay cambios sin commit"; exit 1; }
# Usa la sesión de gh solo en esta orden, sin cambiar la configuración de git.
git -c http.postBuffer=209715200 -c credential.helper= -c credential.helper='!gh auth git-credential' push -u origin main
gh release create "$V" build/la-vitrina.apk build/la-vitrina-linux.zip --repo elchileno77/la-vitrina --target main --title "La Vitrina $V" --notes "${1:-Versión $V}"
