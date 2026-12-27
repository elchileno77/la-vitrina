#!/bin/bash
# Exporta Linux y Android firmado. La clave se lee de ~/.config/la-vitrina y nunca se muestra.
set -eu
cd "$(dirname "$0")/.."
K="$HOME/.config/la-vitrina"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$K/firma.keystore" GODOT_ANDROID_KEYSTORE_RELEASE_USER=lavitrina
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(cat "$K/clave.txt")"; export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
mkdir -p build/linux build/tmp
export TMPDIR="$PWD/build/tmp"      # /tmp tiene cupo y el APK no siempre cabe
godot --headless --path . --export-release Linux build/linux/la-vitrina.x86_64 > build/exp_linux.log 2>&1 & a=$!
godot --headless --path . --export-release Android build/la-vitrina.apk > build/exp_android.log 2>&1 & b=$!
wait $a; wait $b
# Godot a veces termina "bien" aunque la firma falle: se revisa el registro.
if grep -qE "export for preset .* failed|apksigner.* error" build/exp_linux.log build/exp_android.log; then echo "Falló la exportación: ver build/exp_*.log" >&2; exit 1; fi
python3 -I -c "import shutil; shutil.make_archive('build/la-vitrina-linux', 'zip', 'build/linux')"
echo EXPORTADO
