"""Walking grid from a continent's fine terrain (build.py output).

Fine level: sub-cells of 4.17 yd. A sub-cell is blocked when it has no terrain, sits in lava or
slime, or is itself a cliff face. Neighbouring sub-cells connect when the ground between their
centres is no steeper than MAX_SLOPE, or when both are in swimmable water.
Holes in the terrain are where buildings and caves sit; their floors are usually walkable, so
they count as ground.

Coarse level (what the addon gets): cells of B x B sub-cells. Each cell keeps only its biggest
locally connected patch; two neighbouring cells connect when that patch in one touches that patch
in the other across their shared edge.
"""
import sys, numpy as np

TILE = 1600.0 / 3.0
UNIT = TILE / 128.0
MAX_SLOPE_DEG = 50.0
STEP = UNIT * np.tan(np.radians(MAX_SLOPE_DEG))      # yd of rise allowed between centres
HAZARD = {3, 4, 7, 8, 1267}                            # magma and slime liquid types
OCEAN = 1250
SWIM_DEPTH = 1.5                                       # deeper than this, you swim


def fine(z):
    H = z['H']
    corners = np.stack([H[:-1, :-1], H[:-1, 1:], H[1:, :-1], H[1:, 1:]])
    with np.errstate(invalid='ignore'):
        hc = np.nanmean(corners, 0).astype(np.float32)
        spread = (np.nanmax(corners, 0) - np.nanmin(corners, 0)).astype(np.float32)
    del corners
    lt, ls = z['ltype'], z['lsurf']
    has = ~np.isnan(hc)
    hazard = np.isin(lt, list(HAZARD))
    with np.errstate(invalid='ignore'):
        swim = (lt > 0) & ~hazard & ((ls - hc) > SWIM_DEPTH)
    cliff = spread > STEP * 1.6          # the cell's own ground is a wall
    ok = has & ~hazard & (~cliff | swim)
    ocean = swim & (lt == OCEAN)
    # Edges east (between c and c+1) and south (between r and r+1).
    with np.errstate(invalid='ignore'):
        E = ok[:, :-1] & ok[:, 1:] & ((np.abs(hc[:, 1:] - hc[:, :-1]) <= STEP) | (swim[:, :-1] & swim[:, 1:]))
        S = ok[:-1, :] & ok[1:, :] & ((np.abs(hc[1:, :] - hc[:-1, :]) <= STEP) | (swim[:-1, :] & swim[1:, :]))
    return ok, swim, ocean, hc, E, S


def coarse(ok, swim, ocean, hc, E, S, B):
    n = ok.shape[0]
    nc = n // B
    main = np.zeros_like(ok)
    cw = np.zeros((nc, nc), bool)
    cswim = np.zeros((nc, nc), np.uint8)
    ch = np.zeros((nc, nc), np.float32)
    ce = np.zeros((nc, nc), bool)     # cell -> east neighbour
    cs = np.zeros((nc, nc), bool)     # cell -> south neighbour
    rows = np.arange(n)
    for r0 in range(0, n, 128):
        sl = slice(r0, r0 + 128)
        o = ok[sl]
        if not o.any():
            continue
        h, w = o.shape
        idx = np.arange(h * w, dtype=np.int64).reshape(h, w) + 1
        lab = np.where(o, idx, 0)
        # edges inside the band, not crossing coarse-cell borders
        e = E[sl].copy()
        e[:, B - 1::B] = False
        s = S[r0:r0 + 127].copy() if r0 + 128 <= n - 1 else S[r0:n - 1].copy()
        s = np.vstack([s, np.zeros((h - s.shape[0], w), bool)])
        s[B - 1::B, :] = False
        big = np.int64(1) << 62
        for _ in range(2 * B * B):
            L = np.where(lab > 0, lab, big)
            m = L.copy()
            m[:, :-1] = np.where(e, np.minimum(m[:, :-1], L[:, 1:]), m[:, :-1])
            m[:, 1:] = np.where(e, np.minimum(m[:, 1:], L[:, :-1]), m[:, 1:])
            m[:-1, :] = np.where(s[:-1], np.minimum(m[:-1, :], L[1:, :]), m[:-1, :])
            m[1:, :] = np.where(s[:-1], np.minimum(m[1:, :], L[:-1, :]), m[1:, :])
            new = np.where(lab > 0, m, 0)
            if np.array_equal(new, lab):
                break
            lab = new
        # main label per coarse cell: the most common one
        hb, wb = h // B, w // B
        blk = lab.reshape(hb, B, wb, B).transpose(0, 2, 1, 3).reshape(hb, wb, B * B)
        srt = np.sort(blk, axis=2)
        best = np.zeros((hb, wb), np.int64)
        bestn = np.zeros((hb, wb), np.int64)
        run = np.ones((hb, wb), np.int64)
        for k in range(1, B * B + 1):
            if k < B * B:
                same = srt[:, :, k] == srt[:, :, k - 1]
            else:
                same = np.zeros((hb, wb), bool)
            prev = srt[:, :, k - 1]
            end = ~same
            upd = end & (prev > 0) & (run > bestn)
            best = np.where(upd, prev, best)
            bestn = np.where(upd, run, bestn)
            run = np.where(same, run + 1, 1)
        mb = (blk == best[:, :, None]) & (best[:, :, None] > 0)
        m = mb.reshape(hb, wb, B, B).transpose(0, 2, 1, 3).reshape(h, w)
        main[sl] = m
        ci = r0 // B
        good = bestn >= max(4, B * B // 8)
        cw[ci:ci + hb] = good
        sw = swim[sl].reshape(hb, B, wb, B).transpose(0, 2, 1, 3).reshape(hb, wb, B * B)
        oc = ocean[sl].reshape(hb, B, wb, B).transpose(0, 2, 1, 3).reshape(hb, wb, B * B)
        mm = mb
        nsw = (sw & mm).sum(2)
        noc = (oc & mm).sum(2)
        cswim[ci:ci + hb] = np.where(noc * 2 > bestn, 2, np.where(nsw * 2 > bestn, 1, 0))
        hh = np.where(mm, hc[sl].reshape(hb, B, wb, B).transpose(0, 2, 1, 3).reshape(hb, wb, B * B), 0)
        ch[ci:ci + hb] = hh.sum(2) / np.maximum(bestn, 1)
    # crossings between coarse cells
    mc = main & np.repeat(np.repeat(cw, B, 0), B, 1)
    cross_e = E & mc[:, :-1] & mc[:, 1:]
    xe = cross_e[:, B - 1::B]                         # columns at cell borders
    ce[:, :-1] = xe[:, :nc - 1].reshape(nc, B, nc - 1).any(1)
    cross_s = S & mc[:-1, :] & mc[1:, :]
    xs = cross_s[B - 1::B, :]
    cs[:-1, :] = xs[:nc - 1].reshape(nc - 1, nc, B).any(2)
    return cw, cswim, ch, ce, cs


if __name__ == '__main__':
    cont, B = sys.argv[1], int(sys.argv[2])
    z = np.load(f'/tmp/terrain/{cont}.npz')
    ok, swim, ocean, hc, E, S = fine(z)
    print(cont, 'fine ok', ok.mean(), 'swim', swim.mean())
    cw, cswim, ch, ce, cs = coarse(ok, swim, ocean, hc, E, S, B)
    np.savez_compressed(f'/tmp/terrain/{cont}_walk{B}.npz', cw=cw, cswim=cswim, ch=ch, ce=ce, cs=cs)
    print(cont, 'cells', cw.sum(), 'swim', (cswim == 1).sum(), 'ocean', (cswim == 2).sum(),
          'east links', ce.sum(), 'south links', cs.sum())
