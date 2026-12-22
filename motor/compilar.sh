#!/bin/sh
# Compila el motor del port: Godot 4.7.2 + LimboAI v1.8.1 como módulo + parche que monta tu pathogenic.pck.
# Uso: motor/compilar.sh <carpeta de trabajo>   (deja los binarios en <carpeta>/godot/bin)
set -e
W="${1:-$HOME/godot47}"; R="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$W" && cd "$W"
[ -d godot ] || git clone --depth 1 --branch 4.7.2-stable https://github.com/godotengine/godot.git godot
[ -d godot/modules/limboai ] || git clone --depth 1 --branch v1.8.1 https://github.com/limbonaut/limboai.git godot/modules/limboai
cd godot
git apply --check "$R/main_montar_juego.diff" 2>/dev/null && git apply "$R/main_montar_juego.diff"
# Editor sin ventana (pruebas) y plantilla de Windows (mingw-w64 posix)
scons -j"$(nproc)" platform=linuxbsd target=editor x11=no wayland=no alsa=no pulseaudio=no dbus=no speechd=no udev=no fontconfig=no use_llvm=yes linker=lld
scons -j"$(nproc)" platform=windows target=template_release arch=x86_64 d3d12=no
