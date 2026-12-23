# Un «pathogenic.pck» de mentira para el emulador: trae un archivo con el mismo nombre que uno del port.
# Montado el juego, tiene que seguir mandando el del port.
import os, sys, tempfile
sys.path.insert(0, 'tools')
import pck
d = tempfile.mkdtemp()
carga = os.path.join(d, 'carga.gd'); open(carga, 'w').write('extends Node\nfunc _ready():\n\tprint("GANA EL ORIGINAL")\n')
menu = os.path.join(d, 'menu.tscn'); open(menu, 'w').write('[gd_scene format=3]\n\n[node name="Menu" type="Node"]\n')
pck.escribir('falso.pck', (4, 7, 2), [('port/carga.gd', carga), ('scn/ui/start_menus/main_menu.tscn', menu)])
