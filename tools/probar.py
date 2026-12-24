#!/usr/bin/env python3
"""Corre las pruebas del port con el editor de Godot 4.7 sin ventana.
Uso: probar.py <pathogenic.pck original> [prueba ...]   (sin nombres: todas)
GODOT=<ruta del editor 4.7> para elegir binario."""
import os, sys, json, shutil, subprocess, tempfile
sys.path.insert(0, os.path.dirname(__file__))
import armar, generar

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.environ.get('GODOT', '/home/claude/godot47/godot/bin/godot.linuxbsd.editor.x86_64.llvm')
TODAS = ['arranque', 'partida', 'tactil', 'auto', 'survivor', 'mutacion', 'hud', 'guardado', 'organos', 'parasitos', 'diaria', 'sin_juego', 'informe', 'actualizador_1', 'actualizador_2']

def main(orig, nombres):
    # pck de pruebas: el del port + pruebas/port + autoload PruebaPort
    aj = os.path.join(RAIZ, 'tools', 'ajustes_proyecto.json')
    original = open(aj).read()
    d = json.loads(original); d['autoload/PruebaPort'] = '*res://port/pruebas/prueba.gd'
    # El original trae «main_scene.template» (manda en la app exportada). El editor de pruebas no tiene esa
    # marca, así que se imita con «.editor»: sin el juego tiene que salir igualmente la pantalla que lo pide.
    d['application/run/main_scene.editor'] = 'uid://xr5diapanqm4'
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
    # builds de prueba para el actualizador: capa 9.9 que cambia port/prueba_capa.txt
    bpr = os.path.join(RAIZ, 'build', 'pruebas', 'builds'); shutil.rmtree(bpr, ignore_errors=True)
    tmpd = tempfile.mkdtemp(); os.makedirs(os.path.join(tmpd, 'port'))
    open(os.path.join(tmpd, 'port', 'prueba_capa.txt'), 'w').write('capa 9.9\n')
    nuevo = os.path.join(RAIZ, 'build', 'pruebas', 'port_9.9.pck')
    armar.PORT_EXTRA = None
    viejo_port = armar.PORT
    try:
        armar.PORT_EXTRA = tmpd
        armar.PORT = os.path.join(RAIZ, 'pruebas')   # mismo contenido que port.pck de pruebas, salvo el txt
        armar.main(nuevo)
    finally:
        armar.PORT = viejo_port
    # el pck de pruebas lleva port/ + pruebas/; el 9.9 lleva pruebas/ + txt: se compara contra uno igual sin txt
    base_cmp = os.path.join(RAIZ, 'build', 'pruebas', 'port_base.pck')
    armar.PORT_EXTRA = None; armar.PORT = os.path.join(RAIZ, 'pruebas'); armar.main(base_cmp); armar.PORT = viejo_port
    subprocess.run([sys.executable, os.path.join(RAIZ, 'tools', 'hacer_capa.py'), base_cmp, nuevo, '9.9', bpr,
                    '--notas', 'prueba', '--app-min', '0.1'], check=True)
    fallos = 0
    for n in nombres or TODAS:
        if n == 'sin_juego':   # sin pck del juego: tiene que salir la pantalla que lo pide, sin colgarse
            r = subprocess.run([GODOT, '--headless', '--main-pack', salida, '--quit-after', '300', '--', '--sin-informe', '--juego=/no/existe.pck'],
                               capture_output=True, text=True, timeout=300, cwd='/')
            ok = 'PORT FALTA JUEGO' in r.stdout
            if ok:   # elegir el pck desde esa pantalla: se copia a user://juego y el siguiente arranque lo monta
                r = subprocess.run([GODOT, '--headless', '--main-pack', salida, '--quit-after', '20000', '--',
                                    '--sin-informe', '--juego=/no/existe.pck', '--copiar-juego=' + os.path.realpath(juego), '--no-reiniciar'],
                                   capture_output=True, text=True, timeout=600, cwd='/')
                ok = 'PORT JUEGO COPIADO' in r.stdout
                r2 = subprocess.run([GODOT, '--headless', '--main-pack', salida, '--quit-after', '300', '--', '--sin-informe'],
                                    capture_output=True, text=True, timeout=300, cwd='/')
                ok = ok and 'juego/pathogenic.pck' in r2.stdout
                copia = os.path.expanduser('~/.local/share/godot/app_userdata/Pathogenic/juego/pathogenic.pck')
                for l in r2.stdout.splitlines():
                    if 'juego montado desde' in l: copia = l.split('desde ', 1)[1].strip()
                if copia.endswith('juego/pathogenic.pck') and os.path.exists(copia): os.remove(copia)
            print(('PRUEBA OK ' if ok else 'PRUEBA FALLA ') + n)
            fallos += 0 if ok else 1
            continue
        if n == 'informe':   # la sesión muere a la fuerza con el juego abierto: la siguiente enseña el informe
            marca = os.path.expanduser('~/.local/share/godot/app_userdata/Pathogenic/arrancando')
            cmd = [GODOT, '--headless', '--main-pack', salida, '--', '--juego=' + os.path.realpath(juego)]
            p = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, cwd='/')
            try: p.wait(timeout=90)
            except subprocess.TimeoutExpired: p.kill(); p.wait()
            r = subprocess.run(cmd[:4] + ['--quit-after', '300'] + cmd[4:], capture_output=True, text=True, timeout=300, cwd='/')
            ok = 'PORT INFORME' in r.stdout and 'registro de la sesión anterior' in r.stdout and '(no hay registro)' not in r.stdout
            if os.path.exists(marca): os.remove(marca)
            if not ok: print(r.stdout[-1500:], r.stderr[-1500:])
            print(('PRUEBA OK ' if ok else 'PRUEBA FALLA ') + n)
            fallos += 0 if ok else 1
            continue
        extra = ['--actualizador=' + bpr, '--no-reiniciar'] if n.startswith('actualizador') else (['--tactil', '--survivor-ritmo=10'] if n == 'survivor' else ['--tactil'] if n in ('tactil', 'mutacion') else ['--tactil', '--survivor-ritmo=1'] if n in ('hud', 'guardado', 'organos', 'parasitos', 'diaria') else ['--tactil', '--borde=100'] if n == 'auto' else [])
        r = subprocess.run([GODOT, '--headless', '--main-pack', salida, '--', '--prueba=' + n, '--sin-informe', '--juego=' + juego] + extra,
                           capture_output=True, text=True, timeout=900, cwd=os.path.dirname(salida))
        lineas = [l for l in r.stdout.splitlines() if l.startswith('PRUEBA') or 'SCRIPT ERROR' in l or l.startswith('salas')]
        errores = [l for l in (r.stdout + r.stderr).splitlines() if 'SCRIPT ERROR' in l or 'Parse Error' in l]
        print('\n'.join(lineas[-200:]) or f'(sin resultado, código {r.returncode})')
        if r.returncode != 0 or errores:
            fallos += 1
            for l in errores[:5]: print('  ', l)
    print('TODAS OK' if not fallos else f'{fallos} FALLAS')
    sys.exit(1 if fallos else 0)

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2:])
