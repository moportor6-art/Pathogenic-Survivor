#!/usr/bin/env python3
"""Publica una versión como capa del actualizador (formato de Hytale Survivor).
Uso: hacer_capa.py <pck de la app base> <pck nuevo> <versión> <carpeta builds> --notas "…" [--app-min X]
- builds/capas/capa-<versión>.pck: los archivos del pck nuevo que no están igual en el de la app base.
- builds/manifest.json: latest, app_min, app_url, notes y layers (solo la última, como en Hytale)."""
import os, sys, json, hashlib, argparse
sys.path.insert(0, os.path.dirname(__file__))
import pck

URL = "https://github.com/moportor6-art/Pathogenic-Survivor/raw/builds/"

def main():
    a = argparse.ArgumentParser()
    a.add_argument('base'); a.add_argument('nuevo'); a.add_argument('version'); a.add_argument('builds')
    a.add_argument('--notas', default=''); a.add_argument('--app-min')
    o = a.parse_args()
    fb, _, eb = pck.leer(o.base); fn, info, en = pck.leer(o.nuevo)
    def md5(f, e): f.seek(e[1]); return hashlib.md5(f.read(e[2])).digest()
    base = {e[0]: md5(fb, e) for e in eb}
    cambian = [(e[0], (fn, e[1], e[2], md5(fn, e))) for e in en if base.get(e[0]) != md5(fn, e)]
    os.makedirs(os.path.join(o.builds, 'capas'), exist_ok=True)
    nombre = f'capas/capa-{o.version}.pck'
    destino = os.path.join(o.builds, nombre)
    pck.escribir(destino, info[1:4], cambian)
    for viejo in os.listdir(os.path.join(o.builds, 'capas')):   # solo se guarda la última (es acumulativa)
        if viejo != os.path.basename(destino): os.remove(os.path.join(o.builds, 'capas', viejo))
    mp = os.path.join(o.builds, 'manifest.json')
    m = json.load(open(mp)) if os.path.exists(mp) else {}
    capa = {"file": nombre, "size": os.path.getsize(destino), "md5": hashlib.md5(open(destino, 'rb').read()).hexdigest()}
    m.update({"latest": o.version, "version": o.version, "notes": o.notas, "layers": {o.version: {"windows": capa, "android": capa}}})
    if o.app_min: m["app_min"] = o.app_min
    m.setdefault("app_url", {"windows": URL + "windows/PathogenicSurvivor.exe"})
    json.dump(m, open(mp, 'w'), indent=1, ensure_ascii=False)
    print(f"{destino}: {len(cambian)} archivos, {capa['size'] // 1024} KB")

if __name__ == '__main__':
    main()
