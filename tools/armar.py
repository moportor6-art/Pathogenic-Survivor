#!/usr/bin/env python3
"""Arma port.pck: solo lo del port (build/generado/ + port/), sin archivos del juego. Al arrancar, PortCarga
monta debajo TU pathogenic.pck. Uso: armar.py <salida.pck>"""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
import pck

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PORT = os.path.join(RAIZ, 'port')
GEN = os.path.join(RAIZ, 'build', 'generado')   # derivado de tu pck (tools/generar.py)
PORT_EXTRA = None   # probar.py: carpeta con las pruebas, encima de port/
VERSION_PCK = (4, 7, 0)

def main(salida):
    nuevos = {}
    for raiz in [r for r in (GEN, PORT, PORT_EXTRA) if r]:
        for d, _, fs in os.walk(raiz):
            for n in fs:
                if n == '.gitkeep': continue
                nuevos[os.path.relpath(os.path.join(d, n), raiz).replace(os.sep, '/')] = os.path.join(d, n)
    os.makedirs(os.path.dirname(os.path.abspath(salida)), exist_ok=True)
    pck.escribir(salida, VERSION_PCK, sorted(nuevos.items()))
    print(f"{salida}: {len(nuevos)} archivos, {os.path.getsize(salida) // 1048576} MB")

if __name__ == '__main__':
    main(sys.argv[1])
