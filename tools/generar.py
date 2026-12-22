#!/usr/bin/env python3
"""Genera desde tu pck lo que el port necesita derivar del original (va a build/generado, nunca al repo):
- gfx/videos/*.ogv: los videos .mp4 pasados a Theora (720p) para el VideoPlayback del port.
- .godot/global_script_class_cache.cfg: la lista de clases del original más las clases nuevas de port/.
Uso: generar.py <pathogenic.pck original> [--sin-videos]"""
import os, re, sys, subprocess, tempfile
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
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', t.name, '-vf', "scale='min(1280,iw)':-2",
                            '-c:v', 'libtheora', '-q:v', '6', '-c:a', 'libvorbis', '-q:a', '4', dst + '.tmp.ogv'], check=True)
            os.replace(dst + '.tmp.ogv', dst)
        print('video', dst)

def main(orig, sin_videos=False):
    f, _, lista = pck.leer(orig)
    ents = {e[0]: e for e in lista}
    cache_clases(f, ents)
    if not sin_videos: videos(f, ents)
    print('generado en', GEN)

if __name__ == '__main__':
    main(sys.argv[1], '--sin-videos' in sys.argv)
