#!/bin/bash
# Doble clic en este archivo para abrir el menú de mandops.
cd "$(dirname "$0")" || exit 1

if [ ! -x ./mandops ]; then
  echo "Compilando mandops por primera vez…"
  ./build.sh || { echo "No se pudo compilar."; read -r -p "Pulsa Enter para cerrar."; exit 1; }
fi

while true; do
  clear
  echo "======================================"
  echo "  mandops — mandos de PS4 en el Mac"
  echo "======================================"
  echo
  echo "  1) PUENTE CIEGO (mando de PS4 en el Mac, miras la tele de la PS5 por HDMI)"
  echo "  2) Ver qué mandos están conectados"
  echo "  3) Probar el mando (botones, sticks, gatillos)"
  echo "  4) Jugar viendo la PS5 en la pantalla del Mac"
  echo "  5) Salir"
  echo
  read -r -p "Elige una opción [1-5]: " opcion

  case "$opcion" in
    1) clear; ./mandops bridge; echo; read -r -p "Pulsa Enter para volver al menú." ;;
    2) clear; ./mandops list; echo; read -r -p "Pulsa Enter para volver al menú." ;;
    3) ./mandops test ;;
    4) clear; ./mandops play; echo; read -r -p "Pulsa Enter para volver al menú." ;;
    5) exit 0 ;;
    *) echo "Opción no válida."; sleep 1 ;;
  esac
done
