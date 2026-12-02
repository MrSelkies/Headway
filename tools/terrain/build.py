"""Assemble one continent's fine terrain grid from root ADT tiles.

Grid: vertex heights H[R, C] at 4.17 yd spacing (8192+1 per side); sub-cells (between vertices)
carry holes and liquid. Row R runs north->south (world X decreasing), column C west->east
(world Y decreasing). World X of row R = 32*TILE - R*UNIT, world Y of column C = 32*TILE - C*UNIT.
"""
import struct, sys, os, re, glob, numpy as np
from multiprocessing import Pool

TILE = 1600.0 / 3.0
UNIT = TILE / 128.0
N = 64 * 128


def chunks(d, start=0, end=None):
    i, end = start, end or len(d)
    while i < end - 8:
        tag = d[i:i + 4][::-1].decode('latin1')
        size = struct.unpack_from('<I', d, i + 4)[0]
        yield tag, i + 8, size
        i += 8 + size


def read_tile(path):
    d = open(path, 'rb').read()
    H = np.full((129, 129), np.nan, np.float32)
    hole = np.zeros((128, 128), bool)
    ltype = np.zeros((128, 128), np.uint16)      # liquid type per sub-cell, 0 = none
    lsurf = np.full((128, 128), np.nan, np.float32)
    mh2o = None
    for tag, off, size in chunks(d):
        if tag == 'MH2O':
            mh2o = off
            continue
        if tag != 'MCNK':
            continue
        flags, ix, iy = struct.unpack_from('<III', d, off)
        pz = struct.unpack_from('<f', d, off + 112)[0]
        for st, so, ss in chunks(d, off + 128, off + size):
            if st == 'MCVT':
                v = np.frombuffer(d, '<f4', 145, so)
                k = 0
                for r in range(17):
                    if r % 2 == 0:
                        H[iy * 8 + r // 2, ix * 8: ix * 8 + 9] = pz + v[k:k + 9]
                        k += 9
                    else:
                        k += 8
        if flags & 0x10000:
            hb = d[off + 0x14: off + 0x1C]
            for y in range(8):
                for x in range(8):
                    if hb[y] & (1 << x):
                        hole[iy * 8 + y, ix * 8 + x] = True
        else:
            holes = struct.unpack_from('<H', d, off + 60)[0]
            for b in range(16):
                if holes & (1 << b):
                    hx, hy = b % 4, b // 4
                    hole[iy * 8 + hy * 2: iy * 8 + hy * 2 + 2, ix * 8 + hx * 2: ix * 8 + hx * 2 + 2] = True
    if mh2o is not None:
        base = mh2o
        for c in range(256):
            ofsInst, nLayers, _ = struct.unpack_from('<III', d, base + c * 12)
            cy, cx = c // 16, c % 16
            for L in range(nLayers):
                io = base + ofsInst + L * 24
                lt, lvf, mn, mx, xo, yo, w, h, ofsEx, ofsV = struct.unpack_from('<HHffBBBBII', d, io)
                bits = None
                if ofsEx:
                    nb = (w * h + 7) // 8
                    raw = d[base + ofsEx: base + ofsEx + nb]
                    bits = [(raw[i // 8] >> (i % 8)) & 1 for i in range(w * h)]
                vh = None
                if ofsV and lvf != 2:
                    vh = np.frombuffer(d, '<f4', (w + 1) * (h + 1), base + ofsV).reshape(h + 1, w + 1)
                    if not np.all(np.abs(vh) < 5000):
                        vh = None
                for yy in range(h):
                    for xx in range(w):
                        if bits is not None and not bits[yy * w + xx]:
                            continue
                        R, C = cy * 8 + yo + yy, cx * 8 + xo + xx
                        if R < 128 and C < 128:
                            ltype[R, C] = lt
                            sv = float(vh[yy:yy + 2, xx:xx + 2].max()) if vh is not None else mx
                            lsurf[R, C] = sv if np.isnan(lsurf[R, C]) else max(sv, lsurf[R, C])
    return H, hole, ltype, lsurf


def load(args):
    path, = args
    m = re.search(r'_(\d+)_(\d+)\.adt$', path)
    tx, ty = int(m[1]), int(m[2])
    return tx, ty, read_tile(path)


def build(cont, src, out):
    H = np.full((N + 1, N + 1), np.nan, np.float32)
    hole = np.zeros((N, N), bool)
    ltype = np.zeros((N, N), np.uint16)
    lsurf = np.full((N, N), np.nan, np.float32)
    files = sorted(glob.glob(os.path.join(src, cont + '_*_*.adt')))
    with Pool(2) as p:
        for tx, ty, (h, ho, lt, ls) in p.imap_unordered(load, [(f,) for f in files], chunksize=8):
            R0, C0 = ty * 128, tx * 128
            H[R0:R0 + 129, C0:C0 + 129] = np.where(np.isnan(h), H[R0:R0 + 129, C0:C0 + 129], h)
            hole[R0:R0 + 128, C0:C0 + 128] = ho
            ltype[R0:R0 + 128, C0:C0 + 128] = lt
            lsurf[R0:R0 + 128, C0:C0 + 128] = ls
    np.savez(out, H=H, hole=hole, ltype=ltype, lsurf=lsurf, tiles=np.array(
        [[int(x) for x in re.search(r'_(\d+)_(\d+)\.adt$', f).groups()] for f in files]))
    print(cont, len(files), 'tiles; liquid types', np.unique(ltype, return_counts=True))


if __name__ == '__main__':
    build(sys.argv[1], sys.argv[2], sys.argv[3])
