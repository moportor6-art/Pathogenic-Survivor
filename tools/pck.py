#!/usr/bin/env python3
"""Lista/extrae un .pck de Godot 4 (formato 3/4, sin cifrar). Uso: pck.py <pck> [salida] [filtro_regex]"""
import struct, sys, os, re
def leer(pck):
    f = open(pck, 'rb'); h = f.read(40)
    assert h[:4] == b'GDPC'
    ver, ma, mi, pa, flags = struct.unpack('<5I', h[4:24])
    base, diro = struct.unpack('<QQ', h[24:40])
    assert not flags & 1, "directorio cifrado"
    f.seek(diro); n, = struct.unpack('<I', f.read(4)); out = []
    for _ in range(n):
        l, = struct.unpack('<I', f.read(4)); p = f.read(l).rstrip(b'\0').decode()
        off, size = struct.unpack('<QQ', f.read(16)); f.read(16); fl, = struct.unpack('<I', f.read(4))
        out.append((p, off + (base if flags & 2 else 0), size, fl))
    return f, (ver, ma, mi, pa, flags), out
if __name__ == '__main__':
    f, info, ents = leer(sys.argv[1]); print(info, len(ents), file=sys.stderr)
    dst = sys.argv[2] if len(sys.argv) > 2 else None
    filt = re.compile(sys.argv[3]) if len(sys.argv) > 3 else None
    for p, off, size, fl in ents:
        if filt and not filt.search(p): continue
        if not dst: print(size, fl, p); continue
        rel = p.replace('res://', '').lstrip('/'); o = os.path.join(dst, rel)
        os.makedirs(os.path.dirname(o), exist_ok=True); f.seek(off)
        with open(o, 'wb') as w:
            left = size
            while left: b = f.read(min(left, 1 << 22)); w.write(b); left -= len(b)
