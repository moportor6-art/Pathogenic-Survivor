#!/usr/bin/env python3
"""Arma el pck del port: el pck original + build/generado/ + port/ (reemplazan o añaden archivos).
Uso: armar.py <pathogenic.pck original> <salida.pck>
- port/<ruta> sustituye res://<ruta> (o lo añade).
- port/override.cfg va dentro del pck y también junto a la salida (ajustes y autoloads del port)."""
import os, sys, shutil
sys.path.insert(0, os.path.dirname(__file__))
import pck

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PORT = os.path.join(RAIZ, 'port')
GEN = os.path.join(RAIZ, 'build', 'generado')   # derivado del original (tools/generar.py), va debajo de port/

def main(orig, salida):
    f, info, ents = pck.leer(orig)
    nuevos = {}
    for raiz in (GEN, PORT):
        for d, _, fs in os.walk(raiz):
            for n in fs:
                if n == '.gitkeep': continue
                ruta = os.path.relpath(os.path.join(d, n), raiz).replace(os.sep, '/')
                nuevos[ruta] = os.path.join(d, n)
    lista, vistos = [], set()
    for p, off, tam, md5, fl in ents:
        if p in nuevos: lista.append((p, nuevos[p])); vistos.add(p)
        else: lista.append((p, (f, off, tam, md5)))
    for p, src in sorted(nuevos.items()):
        if p not in vistos: lista.append((p, src))
    os.makedirs(os.path.dirname(os.path.abspath(salida)), exist_ok=True)
    pck.escribir(salida, info[1:4], lista)
    if 'override.cfg' in nuevos:
        shutil.copy(nuevos['override.cfg'], os.path.join(os.path.dirname(os.path.abspath(salida)), 'override.cfg'))
    print(f"{salida}: {len(lista)} archivos ({len(vistos)} cambiados, {len(nuevos) - len(vistos)} nuevos)")

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
