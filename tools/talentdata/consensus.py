"""Combine leveling talent orders from several guides into one build per spec.

Each source is "Talent xN@level; ..." (N points ending at that level) or
"Talent r/max T@level" from the Icy Veins reader. Output: Lua steps for TalentBuilds.lua.

Rules:
- A talent's rank is the median of the sources' final ranks (0 when absent). With two
  sources, a talent only one of them takes is held back for the fill step.
- Points left over (to reach 51) go to the held-back talents most sources rank highest.
- Order: each point (talent, rank r) is placed at the average level the sources reach
  rank r; a source that never reaches it counts as level 61.
"""
import re, statistics, json, sys

def parse(s):
    pts = []  # (name, level) per point, in order
    for part in [p.strip() for p in s.split(";") if p.strip()]:
        m = re.match(r"^(.*?) (\d+)/(\d+) \w@(\d+)$", part)
        if m:  # Icy Veins: cumulative rank
            name, to, at = m.group(1), int(m.group(2)), int(m.group(4))
            have = sum(1 for n, _ in pts if n == name)
            n = to - have
        else:
            m = re.match(r"^(.*?)(?: x(\d+))?@(\d+)$", part)
            name, n, at = m.group(1), int(m.group(2) or 1), int(m.group(3))
        for k in range(n):
            pts.append((name, at - (n - 1 - k)))
    return pts

def build(sources, total=51):
    parsed = [parse(s) for s in sources]
    finals = []
    for p in parsed:
        f = {}
        for n, _ in p: f[n] = f.get(n, 0) + 1
        finals.append(f)
    names = []
    for p in parsed:
        for n, _ in p:
            if n not in names: names.append(n)
    rank = {}
    for n in names:
        rs = [f.get(n, 0) for f in finals]
        if len(sources) == 2:
            rank[n] = min(rs)
        else:
            rank[n] = int(statistics.median(rs))
    used = sum(rank.values())
    # trim if over (rare): drop lowest-support points
    while used > total:
        n = min((n for n in names if rank[n] > 0), key=lambda n: (sum(f.get(n, 0) >= rank[n] for f in finals), -names.index(n)))
        rank[n] -= 1; used -= 1
    # fill: talents/ranks the most sources take beyond the consensus
    while used < total:
        best = max(names, key=lambda n: (sum(f.get(n, 0) > rank[n] for f in finals),
                                         sum(f.get(n, 0) for f in finals) - rank[n] * len(finals),
                                         -names.index(n)))
        rank[best] += 1; used += 1
    # place each point at the average level sources reach that rank
    def reach(p, n, r):
        c = 0
        for nm, lv in p:
            if nm == n:
                c += 1
                if c == r: return lv
        return 61
    points = []
    for n in names:
        for r in range(1, rank[n] + 1):
            pos = sum(reach(p, n, r) for p in parsed) / len(parsed)
            points.append((pos, names.index(n), n, r))
    points.sort()
    # keep each talent's ranks in order (they are, as reach is monotone); compress runs
    steps, i = [], 0
    for k, (_, _, n, r) in enumerate(points):
        lvl = 10 + k
        if steps and steps[-1][0] == n:
            steps[-1] = (n, r, lvl)
        else:
            steps.append((n, r, lvl))
    others = sorted({n for f in finals for n in f if rank.get(n, 0) == 0})
    return steps, others

if __name__ == "__main__":
    data = json.load(open(sys.argv[1]))
    for key, spec in data.items():
        steps, others = build(spec["sources"])
        print(key, sum(1 for _ in steps), "steps; others:", others)
        for s in steps: print("   ", s)

def finals_of(p):
    f = {}
    for n, _ in p: f[n] = f.get(n, 0) + 1
    return f

def medoid(sources, names):
    """Pick the source that shares the most talent points with the others; ties go to the first."""
    parsed = [parse(s) for s in sources]
    fs = [finals_of(p) for p in parsed]
    def sim(a, b): return sum(min(a.get(n, 0), b.get(n, 0)) for n in set(a) | set(b))
    scores = [sum(sim(fs[i], fs[j]) for j in range(len(fs)) if j != i) for i in range(len(fs))]
    best = max(range(len(fs)), key=lambda i: (scores[i], -i))
    base = parsed[best]
    steps = []
    for k, (n, _) in enumerate(base):
        r = sum(1 for m, _ in base[:k + 1] if m == n)
        if steps and steps[-1][0] == n: steps[-1] = (n, r, 10 + k)
        else: steps.append((n, r, 10 + k))
    # talents/ranks the base takes that no other source does, and what the others take instead
    solo = {n for n in fs[best] if all(f.get(n, 0) == 0 for j, f in enumerate(fs) if j != best)}
    others = {}
    for j, f in enumerate(fs):
        if j == best: continue
        for n, r in f.items():
            if fs[best].get(n, 0) == 0: others.setdefault(n, []).append(names[j])
    return names[best], scores, steps, solo, others
