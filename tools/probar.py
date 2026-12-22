#!/usr/bin/env python3
"""Corre las pruebas del port con el editor de Godot 4.7 sin ventana.
Uso: probar.py <pathogenic.pck original> [prueba ...]   (sin nombres: todas)
GODOT=<ruta del editor 4.7> para elegir binario."""
import os, sys, json, shutil, subprocess, tempfile
sys.path.insert(0, os.path.dirname(__file__))
import armar, generar

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.environ.get('GODOT', '/home/claude/godot47/godot/bin/godot.linuxbsd.editor.x86_64.llvm')
TODAS = ['arranque', 'partida', 'sin_juego']

def main(orig, nombres):
    # pck de pruebas: el del port + pruebas/port + autoload PruebaPort
    aj = os.path.join(RAIZ, 'tools', 'ajustes_proyecto.json')
    original = open(aj).read()
    d = json.loads(original); d['autoload/PruebaPort'] = '*res://port/pruebas/prueba.gd'
    try:
        open(aj, 'w').write(json.dumps(d, indent=2, ensure_ascii=False))
        generar.main(orig, sin_videos=True)
    finally:
        open(aj, 'w').write(original)
    salida = os.path.join(RAIZ, 'build', 'pruebas', 'port.pck')
    armar.PORT_EXTRA = os.path.join(RAIZ, 'pruebas')
    armar.main(salida)
    juego = os.path.join(RAIZ, 'build', 'pruebas', 'pathogenic.pck')
    if not os.path.exists(juego): os.symlink(os.path.abspath(orig), juego)
    generar.main(orig, sin_videos=True)  # deja generado/ como el del port normal
    fallos = 0
    for n in nombres or TODAS:
        if n == 'sin_juego':   # sin pck del juego: tiene que salir la pantalla que lo pide, sin colgarse
            r = subprocess.run([GODOT, '--headless', '--main-pack', salida, '--quit-after', '300', '--', '--juego=/no/existe.pck'],
                               capture_output=True, text=True, timeout=300, cwd='/')
            ok = 'PORT FALTA JUEGO' in r.stdout
            print(('PRUEBA OK ' if ok else 'PRUEBA FALLA ') + n)
            fallos += 0 if ok else 1
            continue
        r = subprocess.run([GODOT, '--headless', '--main-pack', salida, '--', '--prueba=' + n, '--juego=' + juego],
                           capture_output=True, text=True, timeout=900, cwd=os.path.dirname(salida))
        lineas = [l for l in r.stdout.splitlines() if l.startswith('PRUEBA') or 'SCRIPT ERROR' in l or l.startswith('salas')]
        errores = [l for l in (r.stdout + r.stderr).splitlines() if 'SCRIPT ERROR' in l or 'Parse Error' in l]
        print('\n'.join(lineas[-5:]) or f'(sin resultado, código {r.returncode})')
        if r.returncode != 0 or errores:
            fallos += 1
            for l in errores[:5]: print('  ', l)
    print('TODAS OK' if not fallos else f'{fallos} FALLAS')
    sys.exit(1 if fallos else 0)

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2:])
