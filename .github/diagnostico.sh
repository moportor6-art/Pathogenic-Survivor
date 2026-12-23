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
echo "PROCESO tras informe: $(adb shell pidof $P || echo CERRADO)"
adb shell ls -l /data/data/$P/files /data/data/$P/files/logs
grep -E "godot   :|Godot   :|GodotActivity|AndroidRuntime|DEBUG   :|Fatal signal|JavaClass" logcat.txt | grep -vE "translation|Loading resource" | cut -c1-260 | tail -90
adb exec-out screencap -p > informe.png
grep -q "PORT INFORME" logcat.txt && [ -n "$(adb shell pidof $P)" ] && echo "DIAG_OK: informe" || { echo "DIAG_FALLA informe"; grep -E "SCRIPT ERROR|JavaClass" logcat.txt | head; exit 1; }

# Tercera: con un juego montado, los archivos del port mandan sobre los del juego (y la app sigue abierta)
adb shell am force-stop $P; adb logcat -c
adb shell "rm -f /data/data/$P/files/arrancando; mkdir -p /data/data/$P/files/juego"
adb push falso.pck /data/data/$P/files/juego/pathogenic.pck
adb shell chmod -R 777 /data/data/$P/files/juego
adb shell am start -W -n $P/com.godot.game.GodotAppLauncher
sleep 60
adb logcat -d > logcat.txt
grep -E "godot   :" logcat.txt | grep -E "Port:|GANA|SCRIPT ERROR|Unable|main_menu" | cut -c1-260 | head -30
if grep -q "Port: juego montado desde" logcat.txt && ! grep -q "GANA EL ORIGINAL" logcat.txt && [ -n "$(adb shell pidof $P)" ]; then
  echo "DIAG_OK: manda el port"
  for n in $(seq 1 30); do adb logcat -d > logcat.txt; grep -qE "Port: (al día|fallo de red|sin conexión)" logcat.txt && break; sleep 10; done
  echo "RED: $(adb shell ping -c 1 -W 5 raw.githubusercontent.com 2>&1 | head -2 | tr '\n' ' ')"
  grep -E "godot   : (Port:|.*SSL|.*HTTP)|Skipped [0-9]+ frames|ANR in" logcat.txt | cut -c1-200 | tail -50; adb shell top -H -b -n 1 | head -25
  grep -qE "Port: al día" logcat.txt && echo "DIAG_OK: actualizador conecta" || { echo "DIAG_FALLA actualizador"; exit 1; }
else
  echo "DIAG_FALLA port"; grep -E "godot   :|Godot   :|Fatal" logcat.txt | grep -vE "translation|Loading resource" | cut -c1-260 | tail -60; exit 1
fi
# sin dibujar
