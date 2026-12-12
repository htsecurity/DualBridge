#!/bin/bash
# Compila la herramienta. No necesita dependencias ni internet.
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "Falta swiftc. Instala las Command Line Tools con:  xcode-select --install" >&2
  exit 1
fi

swiftc -O -o mandops main.swift -framework IOKit -framework Foundation -framework CoreGraphics
echo "Compilado: $(pwd)/mandops"
echo "Prueba con:  ./mandops list"
