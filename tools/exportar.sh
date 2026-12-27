#!/bin/bash
# Exporta Linux y Android firmado. La clave se lee de ~/.config/la-vitrina y nunca se muestra.
set -eu
cd "$(dirname "$0")/.."
K="$HOME/.config/la-vitrina"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$K/firma.keystore" GODOT_ANDROID_KEYSTORE_RELEASE_USER=lavitrina
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(cat "$K/clave.txt")"; export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
mkdir -p build/linux
godot --headless --path . --export-release Linux build/linux/la-vitrina.x86_64 > build/exp_linux.log 2>&1 & a=$!
godot --headless --path . --export-release Android build/la-vitrina.apk > build/exp_android.log 2>&1 & b=$!
wait $a; wait $b
python3 -I -c "import shutil; shutil.make_archive('build/la-vitrina-linux', 'zip', 'build/linux')"
echo EXPORTADO
