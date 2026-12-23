#!/usr/bin/env python3
"""Prepara el proyecto Android de Godot (platform/android/java) con el port, para compilar la APK con Gradle.
Uso: apk_preparar.py <port.pck> <carpeta platform/android/java>
- port.pck va a assets/port.pck y arranca como paquete principal; el motor monta luego tu pathogenic.pck debajo.
- assets/_cl_: argumentos de arranque (pantalla completa, fondo negro), como los escribe el editor.
- Nombre «Pathogenic Survivor» e icono (port/icono.png del pck)."""
import os, sys, io, glob, struct, shutil
sys.path.insert(0, os.path.dirname(__file__))
import pck

def main(port_pck, java):
    app = os.path.join(java, 'app')
    assets = os.path.join(app, 'src', 'main', 'assets'); os.makedirs(assets, exist_ok=True)   # sin borrar dexopt/
    f, _, ents = pck.leer(port_pck)
    icono = None
    for p, o, t, _, _ in ents:
        if p == 'port/icono.png': f.seek(o); icono = f.read(t)
    # El pck entero, como paquete principal (igual que en PC). Sueltos en assets, al montar el juego sus
    # archivos tapaban los del port (Sentry, Steam, video) y la app se cerraba al cargar.
    shutil.copyfile(port_pck, os.path.join(assets, 'port.pck'))
    gradle = os.path.join(app, 'build.gradle'); g = open(gradle).read()
    if "noCompress 'pck'" not in g:   # sin comprimir: el motor salta dentro del pck
        assert 'aaptOptions {' in g
        open(gradle, 'w').write(g.replace('aaptOptions {', "aaptOptions {\n            noCompress 'pck'", 1))
    # La plantilla no pide internet (lo añade el exportador, que aquí no se usa): sin él el actualizador no conecta.
    manifiesto = os.path.join(app, 'src', 'main', 'AndroidManifest.xml'); x = open(manifiesto, encoding='utf-8').read()
    if 'android.permission.INTERNET' not in x:
        assert '<application' in x
        open(manifiesto, 'w', encoding='utf-8').write(x.replace('<application',
            '<uses-permission android:name="android.permission.INTERNET" />\n\n    <application', 1))
    args = ['--main-pack', 'res://port.pck', '--xr_mode_regular', '--xr-mode', 'off', '--fullscreen', '--background_color', '#000000']
    cl = struct.pack('<I', len(args)) + b''.join(struct.pack('<I', len(a.encode())) + a.encode() for a in args)
    open(os.path.join(assets, '_cl_'), 'wb').write(cl)
    for x in glob.glob(os.path.join(app, 'res', 'values*', 'godot_project_name_string.xml')):
        open(x, 'w', encoding='utf-8').write('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
                                             '    <string name="godot_project_name_string">Pathogenic Survivor</string>\n</resources>\n')
    if icono:
        from PIL import Image
        im = Image.open(io.BytesIO(icono)).convert('RGBA')
        tam = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
        for d in glob.glob(os.path.join(java, 'lib', 'src', 'main', 'res', 'mipmap-*')):
            dens = os.path.basename(d).split('-')[1]
            if dens not in tam: continue
            n = tam[dens]
            for nombre in ('icon.webp', 'icon_foreground.webp', 'icon_monochrome.webp'):
                p = os.path.join(d, nombre)
                if not os.path.exists(p): continue
                if nombre == 'icon.webp':
                    im.resize((n, n), Image.LANCZOS).save(p, 'WEBP')
                else:   # icono adaptable: el dibujo ocupa el 66 % central de una capa de 108 dp
                    m = int(n * 108 / 48 * (48 / 48)); lienzo = Image.new('RGBA', (int(n * 2.25), int(n * 2.25)), (0, 0, 0, 0))
                    k = int(lienzo.size[0] * 0.62); pieza = im.resize((k, k), Image.LANCZOS)
                    lienzo.paste(pieza, ((lienzo.size[0] - k) // 2,) * 2, pieza)
                    if nombre == 'icon_monochrome.webp':
                        a = lienzo.getchannel('A'); lienzo = Image.new('RGBA', lienzo.size, (255, 255, 255, 0)); lienzo.putalpha(a)
                    lienzo.save(p, 'WEBP')
            fondo = os.path.join(d, 'icon_background.webp')
            if os.path.exists(fondo):
                Image.new('RGBA', (int(n * 2.25),) * 2, (24, 8, 22, 255)).save(fondo, 'WEBP')
    print('assets:', len(ents), 'archivos; icono:', bool(icono))

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
