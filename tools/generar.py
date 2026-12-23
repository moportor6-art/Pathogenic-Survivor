#!/usr/bin/env python3
"""Genera desde tu pck lo que el port necesita derivar del original (va a build/generado, nunca al repo):
- gfx/videos/*.ogv: los videos .mp4 pasados a Theora (720p; la intro, 360p) para el VideoPlayback del port.
- .godot/global_script_class_cache.cfg: la lista de clases del original más las clases nuevas de port/.
- project.binary: los ajustes del original con los cambios de tools/ajustes_proyecto.json.
Uso: generar.py <pathogenic.pck original> [--sin-videos]"""
import os, re, sys, struct, json, subprocess, tempfile
sys.path.insert(0, os.path.dirname(__file__))
import pck

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PORT = os.path.join(RAIZ, 'port')
GEN = os.path.join(RAIZ, 'build', 'generado')

def leer_archivo(f, ent):
    _, o, t, _, _ = ent; f.seek(o); return f.read(t)

def clases_port():
    out = []
    for d, _, fs in os.walk(PORT):
        for n in fs:
            if not n.endswith('.gd'): continue
            p = os.path.join(d, n); txt = open(p, encoding='utf-8').read()
            m = re.search(r'^class_name\s+(\w+)', txt, re.M)
            if not m: continue
            e = re.search(r'^extends\s+(\w+)', txt, re.M)
            out.append((m.group(1), e.group(1) if e else 'RefCounted', bool(re.search(r'^@tool', txt, re.M)),
                        'res://' + os.path.relpath(p, PORT).replace(os.sep, '/')))
    return out

def cache_clases(f, ents):
    txt = leer_archivo(f, ents['.godot/global_script_class_cache.cfg']).decode()
    for nombre, base, tool, ruta in clases_port():
        bloque = re.search(r'\{[^{}]*"class": &"%s"[^{}]*\}' % nombre, txt)
        nuevo = ('{\n"base": &"%s",\n"class": &"%s",\n"icon": "",\n"is_abstract": false,\n"is_tool": %s,\n'
                 '"language": &"GDScript",\n"path": "%s"\n}') % (base, nombre, 'true' if tool else 'false', ruta)
        if bloque: txt = txt.replace(bloque.group(0), nuevo)
        else: txt = txt.rstrip().rstrip(']') + ', ' + nuevo + ']\n'
    escribir('.godot/global_script_class_cache.cfg', txt.encode())

def _cadena(txt):
    b = txt.encode(); return struct.pack('<II', 4, len(b)) + b + b'\0' * ((4 - len(b) % 4) % 4)

def proyecto(f, ents):
    todo = json.load(open(os.path.join(RAIZ, 'tools', 'ajustes_proyecto.json')))
    primero = todo.get('_primero', [])
    ajustes = {k: v for k, v in todo.items() if k not in ('_nota', '_primero')}
    d = leer_archivo(f, ents['project.binary'])
    assert d[:4] == b'ECFG'
    n, = struct.unpack('<I', d[4:8]); p = 8; pares = []
    for _ in range(n):
        kl, = struct.unpack('<I', d[p:p + 4]); k = d[p + 4:p + 4 + kl]; p += 4 + kl
        vl, = struct.unpack('<I', d[p:p + 4]); v = d[p + 4:p + 4 + vl]; p += 4 + vl
        pares.append([k, v])
    claves = {k.decode(): i for i, (k, _) in enumerate(pares)}
    for k, v in ajustes.items():
        if k in claves: pares[claves[k]][1] = _cadena(v)
        elif k in primero: pares.insert(0, [k.encode(), _cadena(v)])
        else: pares.append([k.encode(), _cadena(v)])
    out = b'ECFG' + struct.pack('<I', len(pares))
    for k, v in pares: out += struct.pack('<I', len(k)) + k + struct.pack('<I', len(v)) + v
    escribir('project.binary', out)

def icono(f, ents):
    """port/icono.png (512 px) del icono del juego, para el icono de la APK."""
    import io
    from PIL import Image
    im = Image.open(io.BytesIO(leer_archivo(f, ents['gfx/icon.ico'])))
    mayor = max(im.info.get('sizes', [im.size]))
    im.size = mayor; im = im.convert('RGBA')
    out = io.BytesIO(); im.resize((512, 512), Image.LANCZOS).save(out, 'PNG')
    escribir('port/icono.png', out.getvalue())

def escribir(rel, datos):
    p = os.path.join(GEN, rel); os.makedirs(os.path.dirname(p), exist_ok=True); open(p, 'wb').write(datos)

def videos(f, ents):
    for ruta, ent in ents.items():
        if not (ruta.startswith('gfx/videos/') and ruta.endswith('.mp4')): continue
        dst = os.path.join(GEN, ruta[:-4] + '.ogv')
        if os.path.exists(dst): continue
        with tempfile.NamedTemporaryFile(suffix='.mp4') as t:
            t.write(leer_archivo(f, ent)); t.flush()
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            # la intro del menú dura 6 min: más ligera para que port.pck no pase de ~60 MB
            ancho, q = ('640', '4') if ruta.endswith('intro.mp4') else ('1280', '6')
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', t.name, '-vf', f"scale='min({ancho},iw)':-2",
                            '-c:v', 'libtheora', '-q:v', q, '-c:a', 'libvorbis', '-q:a', '3' if q == '4' else '4', dst + '.tmp.ogv'], check=True)
            os.replace(dst + '.tmp.ogv', dst)
        print('video', dst)

def main(orig, sin_videos=False):
    f, _, lista = pck.leer(orig)
    ents = {e[0]: e for e in lista}
    cache_clases(f, ents)
    proyecto(f, ents)
    escribir('.godot/uid_cache.bin', leer_archivo(f, ents['.godot/uid_cache.bin']))
    icono(f, ents)
    if not sin_videos: videos(f, ents)
    print('generado en', GEN)

if __name__ == '__main__':
    main(sys.argv[1], '--sin-videos' in sys.argv)
