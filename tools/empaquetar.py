#!/usr/bin/env python3
"""Arma la versión de Windows en build/windows: PathogenicSurvivor.exe (plantilla del motor del port),
PathogenicSurvivor.pck (port.pck) y LEEME.txt. Uso: empaquetar.py [plantilla.exe]"""
import os, sys, shutil, subprocess
sys.path.insert(0, os.path.dirname(__file__))
import armar

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLANTILLA = os.environ.get('PLANTILLA_WIN', '/home/claude/godot47/godot/bin/godot.windows.template_release.x86_64.exe')
LEEME = """Pathogenic Survivor (port fangame sin fines de lucro de Pathogenic, de Aberrant Labs / Slug Disco)

Necesitas tu copia de Pathogenic (Steam).
1. Copia PathogenicSurvivor.exe y PathogenicSurvivor.pck en la carpeta del juego
   (Steam > Pathogenic > Administrar > Ver archivos locales), junto a pathogenic.pck.
   Si tu juego está en la ruta normal de Steam (C:, D: o E:), también funciona desde cualquier carpeta.
2. Abre PathogenicSurvivor.exe.

Tu juego original no se modifica. Las partidas del port se guardan aparte.
Windows puede avisar de que el programa no está firmado: "Más información" > "Ejecutar de todas formas".
"""

def main(plantilla=PLANTILLA):
    d = os.path.join(RAIZ, 'build', 'windows'); os.makedirs(d, exist_ok=True)
    armar.main(os.path.join(d, 'PathogenicSurvivor.pck'))
    shutil.copy(plantilla, os.path.join(d, 'PathogenicSurvivor.exe'))
    open(os.path.join(d, 'LEEME.txt'), 'w', encoding='utf-8', newline='\r\n').write(LEEME)
    for n in sorted(os.listdir(d)): print(n, os.path.getsize(os.path.join(d, n)) // 1048576, 'MB')

if __name__ == '__main__':
    main(*sys.argv[1:])
