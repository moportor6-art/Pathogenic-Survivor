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

# Segunda comprobación: con la marca de «cierre inesperado» tiene que salir el informe
adb root; sleep 5
adb shell am force-stop $P; adb logcat -c
adb shell "touch /data/data/$P/files/arrancando"
adb shell am start -W -n $P/com.godot.game.GodotAppLauncher
sleep 60
adb logcat -d > logcat.txt
grep -E "godot   :" logcat.txt | grep -vE "translation|   at: |Loading resource" | cut -c1-250 | grep -A14 "PORT INFORME" | head -40
adb exec-out screencap -p > informe.png
grep -q "PORT INFORME" logcat.txt && [ -n "$(adb shell pidof $P)" ] && echo "DIAG_OK: informe" || { echo "DIAG_FALLA informe"; grep -E "SCRIPT ERROR|JavaClass" logcat.txt | head; exit 1; }
