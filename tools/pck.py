#!/usr/bin/env python3
"""Lee/escribe .pck de Godot 4 (formato 3/4, sin cifrar).
Uso: pck.py <pck> [salida] [filtro_regex]   (sin salida: lista)"""
import struct, sys, os, re, hashlib

def leer(pck):
    """-> (archivo abierto, (ver, mayor, menor, parche, flags), [(ruta, ofs_absoluto, tam, md5, flags)])"""
    f = open(pck, 'rb'); h = f.read(40)
    assert h[:4] == b'GDPC', "no es un pck"
    ver, ma, mi, pa, flags = struct.unpack('<5I', h[4:24])
    base, diro = struct.unpack('<QQ', h[24:40])
    assert not flags & 1, "directorio cifrado"
    f.seek(diro); n, = struct.unpack('<I', f.read(4)); out = []
    for _ in range(n):
        l, = struct.unpack('<I', f.read(4)); p = f.read(l).rstrip(b'\0').decode()
        off, size = struct.unpack('<QQ', f.read(16)); md5 = f.read(16); fl, = struct.unpack('<I', f.read(4))
        out.append((p, off + base, size, md5, fl))
    return f, (ver, ma, mi, pa, flags), out

def escribir(salida, version, entradas):
    """entradas: [(ruta_res, fuente)] con fuente = (archivo, ofs, tam, md5) o una ruta de disco."""
    ma, mi, pa = version
    with open(salida, 'wb') as w:
        cab = b'GDPC' + struct.pack('<5I', 4, ma, mi, pa, 2) + struct.pack('<QQ', 0, 0) + b'\0' * 64
        w.write(cab); base = len(cab)
        w.write(b'\0' * ((16 - base % 16) % 16)); base = w.tell()
        dire = []
        for ruta, src in entradas:
            ofs = w.tell() - base
            if isinstance(src, str):
                datos = open(src, 'rb').read(); w.write(datos); tam = len(datos); md5 = hashlib.md5(datos).digest()
            else:
                f, o, tam, md5 = src; f.seek(o); falta = tam
                while falta:
                    b = f.read(min(falta, 1 << 22)); w.write(b); falta -= len(b)
            w.write(b'\0' * ((16 - w.tell() % 16) % 16))
            dire.append((ruta, ofs, tam, md5))
        diro = w.tell()
        w.write(struct.pack('<I', len(dire)))
        for ruta, ofs, tam, md5 in dire:
            b = ruta.encode(); pad = (4 - len(b) % 4) % 4
            w.write(struct.pack('<I', len(b) + pad) + b + b'\0' * pad + struct.pack('<QQ', ofs, tam) + md5 + struct.pack('<I', 0))
        w.seek(24); w.write(struct.pack('<QQ', base, diro))

if __name__ == '__main__':
    f, info, ents = leer(sys.argv[1]); print(info, len(ents), file=sys.stderr)
    dst = sys.argv[2] if len(sys.argv) > 2 else None
    filt = re.compile(sys.argv[3]) if len(sys.argv) > 3 else None
    for p, off, size, md5, fl in ents:
        if filt and not filt.search(p): continue
        if not dst: print(size, fl, p); continue
        o = os.path.join(dst, p.replace('res://', '').lstrip('/'))
        os.makedirs(os.path.dirname(o), exist_ok=True); f.seek(off)
        with open(o, 'wb') as w:
            left = size
            while left: b = f.read(min(left, 1 << 22)); w.write(b); left -= len(b)
