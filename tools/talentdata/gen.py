"""Write the class tables for QuestRoute/TalentBuilds.lua from sources*.json.

Usage: python3 gen.py > builds.lua
Each spec follows the guide that agrees most with the others (see consensus.medoid).
"""
import json
from consensus import medoid

SPECS = [  # class, json key, build key, name, tree, summary, source labels (in sources order)
    ("WARLOCK", "WARLOCK affliction", "affliction", "Affliction", 1, "DoTs and drains: low downtime, steady solo leveling.", ["Icy Veins", "Method"]),
    ("WARLOCK", "WARLOCK demonology", "demonology", "Demonology", 2, "A tougher demon does the work; Affliction after 40.", ["Icy Veins", "Method"]),
    ("WARLOCK", "WARLOCK destruction", "destruction", "Destruction", 3, "Fire and Shadow burst; slower early on.", ["Icy Veins", "Method"]),
    ("MAGE", "MAGE frost", "frost", "Frost", 3, "Frostbolt and freezes: safe, controlled solo leveling.", ["Icy Veins", "Method"]),
    ("MAGE", "MAGE arcane", "arcane", "Arcane", 1, "Arcane Blast and Missile Barrage; strong burst.", ["Icy Veins", "Mobalytics (MrRonit)"]),
    ("WARRIOR", "WARRIOR arms", "arms", "Arms", 1, "Big two-handed hits; Mortal Strike at 40.", ["Icy Veins", "Method", "Mobalytics (LudiDeo)"]),
    ("WARRIOR", "WARRIOR protection", "protection", "Protection", 3, "Sword and board: sturdy, and ready to tank dungeons.", ["Icy Veins", "Method"]),
    ("HUNTER", "HUNTER bm", "beastmastery", "Beast Mastery", 1, "Your pet does the heavy lifting.", ["Icy Veins", "Method", "Mobalytics (Vareion)"]),
    ("ROGUE", "ROGUE combat", "combat", "Combat", 2, "Steady melee damage; Blade Flurry and Adrenaline Rush.", ["Icy Veins", "Method", "Mobalytics (Scorpius)"]),
    ("ROGUE", "ROGUE subtlety", "subtlety", "Subtlety", 3, "Openers from stealth and big burst.", ["Icy Veins", "Method", "Mobalytics (Rogue's Diary)"]),
    ("ROGUE", "ROGUE assassination", "assassination", "Assassination", 1, "Poisons, crits and Mutilate at 40.", ["Icy Veins", "Method"]),
    ("PRIEST", "PRIEST shadow", "shadow", "Shadow", 3, "DoTs and Mind Flay; Shadowform at 40.", ["Icy Veins", "Method", "Mobalytics"]),
    ("PALADIN", "PALADIN ret", "retribution", "Retribution", 3, "Two-handed weapon, seals and judgements.", ["Icy Veins", "Method", "Mobalytics (Whiter)"]),
    ("PALADIN", "PALADIN protection", "protection", "Protection", 2, "Shield and holy damage: tough, and ready to tank.", ["Icy Veins", "Method"]),
    ("SHAMAN", "SHAMAN enh", "enhancement", "Enhancement", 2, "Melee with Stormstrike and weapon procs.", ["Icy Veins", "Method", "Mobalytics (NickTew)"]),
    ("DRUID", "DRUID feral", "feral", "Feral", 2, "Cat for damage, bear when it gets rough.", ["Icy Veins", "Method"]),
    ("DRUID", "DRUID balance", "balance", "Balance", 1, "Spells from range; Moonkin Form at 40.", ["Icy Veins", "Method"]),
]
CLASS_ORDER = ["WARLOCK", "MAGE", "WARRIOR", "HUNTER", "ROGUE", "PRIEST", "PALADIN", "SHAMAN", "DRUID"]

def q(s): return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'

data = {}
for f in ("sources.json", "sources2.json"):
    data.update(json.load(open(f)))

blocks = {}
for cls, jkey, key, name, tree, summary, labels in SPECS:
    plain = [s.split(' (')[0] for s in labels]
    base, scores, steps, solo, others = medoid(data[jkey]["sources"], plain)
    bi = plain.index(base)
    order = [labels[bi]] + [s for i, s in enumerate(labels) if i != bi]
    # most-shared alternatives first, at most six
    oth = sorted(others, key=lambda n: (-len(others[n]), n))[:6]
    othtxt = ", ".join(oth)
    lines, prev, total = [], {}, 0
    for n, r, lv in steps:
        total += r - prev.get(n, 0); prev[n] = r
        assert total == lv - 9, (jkey, n, r, lv, total)
        extra = ""
        if n in solo and othtxt:
            extra = ", nil, " + q(othtxt + " (other guides take these instead)")
        lines.append("        { %s, %d, %d%s }," % (q(n), r, lv, extra))
    assert total == 51, (jkey, total)
    blocks.setdefault(cls, []).append(
        "    {\n      key = %s, name = %s, tree = %d,\n      summary = %s,\n      sources = { %s },\n      others = %s,\n      steps = {\n%s\n      },\n    },"
        % (q(key), q(name), tree, q(summary), ", ".join(q(s) for s in order), q(othtxt) if othtxt else "nil", "\n".join(lines)))

defaults = {}
for cls, _, key, *_ in SPECS:
    defaults.setdefault(cls, key)
out = []
for cls in CLASS_ORDER:
    out.append("  %s = {\n    default = %s,\n%s\n  }," % (cls, q(defaults[cls]), "\n".join(blocks[cls])))
print("\n".join(out))
