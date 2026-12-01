import sys, lupa.lua51 as l
rt = l.LuaRuntime(unpack_returned_tuples=True)
ok = True
chk = rt.eval('function(s, n) local f, e = loadstring(s, n); if f then return "OK" else return e end end')
for f in sys.argv[1:]:
    r = chk(open(f, encoding='utf-8').read(), f)
    print(r if r != "OK" else "OK " + f)
    ok = ok and r == "OK"
sys.exit(0 if ok else 1)
