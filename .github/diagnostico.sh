# Abre la app dos veces (la primera puede caer en pleno arranque del emulador) y comprueba que se queda abierta
P=com.moportor6.pathogenicsurvivor
ok=0
for intento in 1 2; do
  adb shell am force-stop $P; adb logcat -c
  adb shell am start -W -n $P/com.godot.game.GodotAppLauncher
  sleep 60
  adb logcat -d > logcat.txt
  pid=$(adb shell pidof $P)
  echo "INTENTO $intento PROCESO: ${pid:-CERRADO}"
  grep -E "PORT |godot   :|Godot   :|GodotActivity|GodotFragment|AndroidRuntime|Fatal|DEBUG   |$P|[Cc]onfiguration|Relaunch|relaunch" logcat.txt \
    | grep -vE "translation|   at: |IconCache|WindowManagerShell|TransitionRequest" | cut -c1-330 | head -150
  adb exec-out screencap -p > pantalla.png
  if [ -n "$pid" ] && grep -q "PORT FALTA JUEGO" logcat.txt; then ok=1; echo "DIAG_OK: intento $intento abre y pide el pck"; break; fi
done
[ $ok = 1 ] || { echo DIAG_FALLA; exit 1; }
