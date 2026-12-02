#!/usr/bin/env python3
"""Cambia una DLL de 2018 que sacó AssetRipper por el paquete oficial de Unity, sin romper referencias.

Uso: remap.py PROYECTO NOMBRE_DLL CARPETA_PAQUETE [CARPETA_EXTRA ...]
 - Scripts: las referencias {fileID: <hash>, guid: <guid de la DLL>, type: 3} pasan a
   {fileID: 11500000, guid: <guid del .cs del paquete>, type: 3}. El hash es el que usa Unity para una
   clase dentro de una DLL: MD4("s\\0\\0\\0" + espacio_de_nombres + clase), primeros 4 bytes.
 - Shaders (.shader, por su nombre) y compute shaders (.compute, por nombre de archivo): los que sacó
   AssetRipper (vacíos) se cambian por los del paquete y se borran.
 - Al final borra la DLL.
"""
import os, re, struct, sys

def md4(data: bytes) -> bytes:
    def F(x, y, z): return (x & y) | (~x & z)
    def G(x, y, z): return (x & y) | (x & z) | (y & z)
    def H(x, y, z): return x ^ y ^ z
    def rol(v, s): v &= 0xFFFFFFFF; return ((v << s) | (v >> (32 - s))) & 0xFFFFFFFF
    msg = bytearray(data); ml = (8 * len(data)) & 0xFFFFFFFFFFFFFFFF
    msg.append(0x80)
    while len(msg) % 64 != 56: msg.append(0)
    msg += struct.pack('<Q', ml)
    a, b, c, d = 0x67452301, 0xefcdab89, 0x98badcfe, 0x10325476
    for i in range(0, len(msg), 64):
        X = struct.unpack('<16I', msg[i:i + 64]); A, B, C, D = a, b, c, d
        for k in range(16):
            s = (3, 7, 11, 19)[k % 4]
            if k % 4 == 0: a = rol(a + F(b, c, d) + X[k], s)
            elif k % 4 == 1: d = rol(d + F(a, b, c) + X[k], s)
            elif k % 4 == 2: c = rol(c + F(d, a, b) + X[k], s)
            else: b = rol(b + F(c, d, a) + X[k], s)
        for j, k in enumerate((0, 4, 8, 12, 1, 5, 9, 13, 2, 6, 10, 14, 3, 7, 11, 15)):
            s = (3, 5, 9, 13)[j % 4]
            if j % 4 == 0: a = rol(a + G(b, c, d) + X[k] + 0x5a827999, s)
            elif j % 4 == 1: d = rol(d + G(a, b, c) + X[k] + 0x5a827999, s)
            elif j % 4 == 2: c = rol(c + G(d, a, b) + X[k] + 0x5a827999, s)
            else: b = rol(b + G(c, d, a) + X[k] + 0x5a827999, s)
        for j, k in enumerate((0, 8, 4, 12, 2, 10, 6, 14, 1, 9, 5, 13, 3, 11, 7, 15)):
            s = (3, 9, 11, 15)[j % 4]
            if j % 4 == 0: a = rol(a + H(b, c, d) + X[k] + 0x6ed9eba1, s)
            elif j % 4 == 1: d = rol(d + H(a, b, c) + X[k] + 0x6ed9eba1, s)
            elif j % 4 == 2: c = rol(c + H(d, a, b) + X[k] + 0x6ed9eba1, s)
            else: b = rol(b + H(c, d, a) + X[k] + 0x6ed9eba1, s)
        a, b, c, d = (a + A) & 0xFFFFFFFF, (b + B) & 0xFFFFFFFF, (c + C) & 0xFFFFFFFF, (d + D) & 0xFFFFFFFF
    return struct.pack('<4I', a, b, c, d)

def file_id(ns: str, name: str) -> int:
    return struct.unpack('<i', md4(("s\0\0\0" + ns + name).encode('utf-8'))[:4])[0]

def guid_of(path):
    try:
        with open(path + '.meta', encoding='utf-8', errors='ignore') as f:
            m = re.search(r'^guid:\s*([0-9a-f]{32})', f.read(), re.M)
            return m.group(1) if m else None
    except OSError:
        return None

def walk(root, exts):
    for d, _, fs in os.walk(root):
        for f in fs:
            if os.path.splitext(f)[1].lower() in exts:
                yield os.path.join(d, f)

SHADER_NAME = re.compile(r'^\s*Shader\s+"([^"]+)"', re.M)

def main():
    proj, dll, pkgs = sys.argv[1], sys.argv[2], sys.argv[3:]
    assets = os.path.join(proj, 'Assets')
    dll_path = next((p for p in walk(assets, {'.dll'}) if os.path.basename(p) == dll), None)
    dll_guid = guid_of(dll_path) if dll_path else None
    print(f"[remap] {dll}: {'GUID ' + dll_guid if dll_guid else 'no está en el proyecto'}")

    scripts, shaders, computes = {}, {}, {}
    for pk in pkgs:
        for p in walk(pk, {'.cs'}):
            if '/Editor/' in p.replace('\\', '/') or '/Tests/' in p.replace('\\', '/'): continue
            g = guid_of(p)
            if not g: continue
            src = open(p, encoding='utf-8', errors='ignore').read()
            m = re.search(r'^\s*namespace\s+([\w.]+)', src, re.M)
            name = os.path.splitext(os.path.basename(p))[0]
            if re.search(r'\bclass\s+' + re.escape(name) + r'\b', src):
                scripts[file_id(m.group(1) if m else '', name)] = g
        for p in walk(pk, {'.shader'}):
            m = SHADER_NAME.search(open(p, encoding='utf-8', errors='ignore').read()); g = guid_of(p)
            if m and g: shaders[m.group(1)] = g
        for p in walk(pk, {'.compute'}):
            g = guid_of(p)
            if g: computes[os.path.basename(p).lower()] = g
    print(f"[remap] paquete: {len(scripts)} scripts, {len(shaders)} shaders, {len(computes)} compute")

    # Assets sacados por AssetRipper que tienen equivalente en el paquete
    guid_map, borrar = {}, []
    for p in walk(assets, {'.shader'}):
        m = SHADER_NAME.search(open(p, encoding='utf-8', errors='ignore').read()); g = guid_of(p)
        if m and g and m.group(1) in shaders and shaders[m.group(1)] != g:
            guid_map[g] = shaders[m.group(1)]; borrar.append(p)
    for p in walk(assets, {'.compute'}):
        g = guid_of(p); n = os.path.basename(p).lower()
        if g and n in computes and computes[n] != g:
            guid_map[g] = computes[n]; borrar.append(p)

    ref = re.compile(r'\{fileID: (-?\d+), guid: ([0-9a-f]{32}), type: (\d)\}')
    n_scripts = n_assets = n_files = sin = 0
    faltan = {}
    def sub(m):
        nonlocal n_scripts, n_assets, sin
        fid, g, t = int(m.group(1)), m.group(2), m.group(3)
        if dll_guid and g == dll_guid:
            if fid in scripts:
                n_scripts += 1; return '{fileID: 11500000, guid: %s, type: 3}' % scripts[fid]
            sin += 1; faltan[fid] = faltan.get(fid, 0) + 1; return m.group(0)
        if g in guid_map:
            n_assets += 1; return '{fileID: %d, guid: %s, type: %s}' % (fid, guid_map[g], t)
        return m.group(0)
    exts = {'.unity', '.prefab', '.asset', '.mat', '.controller', '.overridecontroller', '.anim', '.playable',
            '.mask', '.physicmaterial', '.physicsmaterial2d', '.guiskin', '.spriteatlas', '.rendertexture',
            '.lighting', '.preset', '.signal', '.flare', '.cubemap', '.fontsettings'}
    for p in list(walk(assets, exts)) + list(walk(os.path.join(proj, 'ProjectSettings'), {'.asset'})):
        try:
            with open(p, 'rb') as f:
                if not f.read(5).startswith(b'%YAML'): continue
            src = open(p, encoding='utf-8', errors='surrogateescape').read()
        except OSError:
            continue
        new = ref.sub(sub, src)
        if new != src:
            n_files += 1
            open(p, 'w', encoding='utf-8', errors='surrogateescape').write(new)
    for p in borrar + ([dll_path] if dll_path else []):
        for q in (p, p + '.meta'):
            if os.path.exists(q): os.remove(q)
    print(f"[remap] {n_files} archivos tocados: {n_scripts} refs de script, {n_assets} refs de shader/compute, "
          f"{len(borrar)} shaders sustituidos, {sin} refs de la DLL sin equivalente ({len(faltan)} clases)")

if __name__ == '__main__':
    main()
