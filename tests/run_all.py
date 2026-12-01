#!/usr/bin/env python3
"""Headway's test suite: runs every tests/run*.py against a mock WoW + Questie world and compares
each one's output with its saved result in tests/expected/. A difference means behaviour changed:
look at it, and if the change is intended, save the new result with --update.

  python3 run_all.py                 run everything
  python3 run_all.py run47 run59     run some
  python3 run_all.py --update [..]   save the current output as the expected result

Needs Python 3 and lupa (pip install lupa)."""
import os, sys, subprocess, difflib, glob

HERE = os.path.dirname(os.path.abspath(__file__))
EXP = os.path.join(HERE, "expected")
args = [a for a in sys.argv[1:] if not a.startswith("--")]
update = "--update" in sys.argv
names = [a.replace(".py", "") for a in args] or sorted(
    (os.path.basename(p)[:-3] for p in glob.glob(os.path.join(HERE, "run[0-9]*.py"))),
    key=lambda n: int(n[3:]))
os.makedirs(EXP, exist_ok=True)
failed = 0
for n in names:
    try:
        out = subprocess.run([sys.executable, n + ".py"], cwd=HERE, capture_output=True, text=True, timeout=1200)
        text = out.stdout + (("\n[stderr]\n" + out.stderr) if out.returncode else "")
    except subprocess.TimeoutExpired:
        text = "[timed out]"
    path = os.path.join(EXP, n + ".txt")
    if update or not os.path.exists(path):
        open(path, "w").write(text)
        print("saved  ", n)
        continue
    want = open(path).read()
    if text == want:
        print("pass   ", n)
    else:
        failed += 1
        print("CHANGED", n)
        for line in list(difflib.unified_diff(want.splitlines(), text.splitlines(), "expected", "now", lineterm="", n=1))[:30]:
            print("        " + line)
print("\n%d of %d changed" % (failed, len(names)) if failed else "\nall %d match" % len(names))
sys.exit(1 if failed else 0)
