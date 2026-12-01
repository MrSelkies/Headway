exec(open("run6.py").read().split('sc = sys.argv[1]')[0])
rt.execute("""
  GUILD = { { "Burnin-Realm", 18 }, { "Phoneguy-Realm", 19, mobile = true }, { "Kaelra-Realm", 20 }, { "Oldtimer-Realm", 60 } }
  function GetNumGuildMembers() return #GUILD end
  function UnitGUID() return "Player-1-ME" end
  function GetGuildRosterInfo(i) local g = GUILD[i]
    return g[1], "Member", 1, g[2], "Warrior", "Barrens", "", "", true, 0, "WARRIOR", 0, 0, g.mobile or false, false, 0, i == 1 and "Player-1-ME" or ("Player-1-" .. i) end
""")
res = QR.Compute()
for line in show(res.rows).splitlines():
    if "guild member" in line: print(line)
