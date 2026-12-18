"""Simulare Monte Carlo a progresului, minut cu minut, cu regulile reale ale jocului.
Preturile sunt citite din Config. Rulare: .claude/venv/Scripts/python.exe sim/economy.py"""
import re, random, pathlib, statistics as S

CFG = pathlib.Path(__file__).parent.parent / "src/shared/Config"
def num(s): return eval(s.replace("_", ""), {"__builtins__": {}})
def field(b, k): return num(re.search(rf"\b{k} = ([\d.* /_]+)", b).group(1))
ITEMS = []
for b in re.split(r"\n\t\{\n", (CFG / "ItemsConfig.luau").read_text(encoding="utf-8"))[1:9]:
    lo, hi = map(int, re.search(r"min = (\d+), max = (\d+)", b).groups())
    ITEMS.append(dict(id=re.search(r'id = "(\w+)"', b).group(1), t=field(b, "timpMaturare") / 60, cost=field(b, "pretCumparare"),
                      val=field(b, "valoareBaza"), lo=lo, hi=hi, p=field(b, "sansaMagazin")))
assert len(ITEMS) == 8 and ITEMS[-1]["id"] == "TruffleWheel"
up = (CFG / "UpgradesPlusConfig.luau").read_text(encoding="utf-8")
SINKS = [s for s in ((a, num(b)) for a, b in re.findall(r'id = "(\w+)",\n(?:\t+(?:nume|descri)\w* = .*\n)+\t+pret = ([\d_]+)', up)) if s[1] > 0]
assert len(SINKS) == 12, SINKS
RANKS = [(a, num(b), int(c)) for a, b, c in re.findall(r'id = "(\w+)".*?castig = ([\d_]+), retete = (\d+)', up)]
TOOLS = [("CiocanCupru", 2500, 5), ("DaltaRunica", 40000, 15)]
SHELVES = [(f"Raft {n+2}", int(250 * 2.6 ** (n - 1))) for n in range(1, 7)]
EVENTS = [(40, None, 0, 0), (30, "blue", .012, 5), (22, "ice", .008, 10), (8, "glow", .006, 25), (3, "cosmic", .004, 50)]

CV = (CFG / "CaravanConfig.luau").read_text(encoding="utf-8")
RC = int(re.search(r"RerollBase = (\d+)", CV).group(1)); RG = float(re.search(r"RerollGrowth = ([\d.]+)", CV).group(1)); RMAX = int(re.search(r"RerollMax = (\d+)", CV).group(1)); RSHARE = float(re.search(r"RerollMaxShare = ([\d.]+)", CV).group(1))
RCOST = lambda n: int(RC * RG ** n / 50 + .5) * 50
SCROLL_P = num(re.search(r"sansaMagazin = ([\d.]+)", (CFG / "CaravanConfig.luau").read_text(encoding="utf-8")).group(1))
SCROLL_COST = lambda n: 2500 if n <= 5 else 8000 if n == 6 else 25000
def roll(R): return {i: R.randint(d["lo"], d["hi"]) if R.random() < d["p"] else 0 for i, d in enumerate(ITEMS)}

def play(seed, prof, days, skip=()):
    R = random.Random(seed)
    own, rec, shelves, tool, frag = set(), {0, 1, 2, 3}, 2, 0, 0
    bani = life = 300.0; luck = 0.0; plasate = []; online = 0; at = {}; ranks = {}
    todo = sorted([x for x in SINKS if x[0] not in skip] + SHELVES, key=lambda x: x[1])
    stock = {}; ev = None; nextev = R.uniform(5, 7); evend = 0
    per, ses = prof["sessions"], prof["minutes"]
    for day in range(days):
        for _ in range(per):
            for m in range(ses):
                online += 1
                passive = (.2 if "Hearth" in own else 0) + (.15 if "SootDuster" in own else 0)
                if m % 5 == 0: stock = roll(R); rr = 0; scroll = R.random() < SCROLL_P
                nextev -= 1
                if ev is None and nextev <= 0: ev = R.choices(EVENTS, [e[0] for e in EVENTS])[0]; evend = 2; got = False
                speed = 1 + prof["door"] + passive + (.25 if ev and ev[1] is None else 0)
                deep = min(len(plasate), 8) if "DeepBasement" in own else 0  # cele mai lente baze stau in Crama
                for p in sorted(plasate, key=lambda p: -ITEMS[p["i"]]["t"])[:deep]: p["g"] += .1
                for p in plasate: p["g"] += speed
                if ev:
                    if ev[1]:
                        boost = 2 if (ev[1] == "blue" and "MossFountain" in own) or (ev[1] == "ice" and "CopperChimes" in own) else 1
                        pr = ev[2] * boost * (1 if ev[1] in ("glow", "cosmic") else 1 + luck)
                        for p in plasate:
                            if ev[1] not in p["m"] and len(p["m"]) < 3 and R.random() < 1 - (1 - min(1, pr)) ** 12: p["m"][ev[1]] = ev[3]; luck = 0; got = True
                    evend -= 1
                    if evend <= 0:
                        if ev[1] and not got: luck = min(.5, luck + .05)
                        ev = None; nextev = R.uniform(5, 7)
                # recoltare: cel mult 10 pe minut
                for p in [p for p in plasate if p["g"] >= ITEMS[p["i"]]["t"]][:10]:
                    plasate.remove(p); d = ITEMS[p["i"]]; perf = R.random() < prof["perfect"]
                    v = d["val"] * p["s"] ** 1.5 * (1 + sum(x - 1 for x in p["m"].values())) * (1, 1.25, 1.6)[tool] * (1.5 if perf else 1)
                    k = (1, 1.5, 2.5)[tool] * (2 if perf else 1); gain = v * (prof["board"] if R.random() < prof["boardshare"] else 1)
                    if R.random() < .06 * k: gain += 2 * v
                    if R.random() < .015 * k: gain += 6 * v
                    if R.random() < .05 * k and len(rec) < 8: rec.add(R.choice([i for i in range(8) if i not in rec]))
                    if R.random() < .12 * k: frag += 1
                    if not p["m"]: luck = min(.5, luck + .01)
                    bani += gain; life += gain
                # cumparaturi: intai plantele, apoi imbunatatirile (cu rezerva de lucru)
                left = ses - m
                free = shelves * 4 - len(plasate)
                order = sorted(rec, key=lambda i: -(ITEMS[i]["val"] - ITEMS[i]["cost"]) / (1 if left <= 6 else max(1.5, ITEMS[i]["t"])))
                while True:
                    if scroll and len(rec) < 8 and bani >= SCROLL_COST(len(rec)) * 1.5: bani -= SCROLL_COST(len(rec)); scroll = False; rec.add(R.choice([i for i in range(8) if i not in rec]))
                    for i in order:
                        while free > 0 and stock[i] > 0 and bani >= ITEMS[i]["cost"]:
                            stock[i] -= 1; free -= 1; bani -= ITEMS[i]["cost"]
                            plasate.append(dict(i=i, g=0, m={}, s=R.uniform(1.6, 2.8) if R.random() < .06 else R.uniform(.9, 1.15)))
                    # reimprospatare: doar daca bazele asteptate aduc mai mult decat costa
                    gain = sum(ITEMS[i]["p"] * (ITEMS[i]["lo"] + ITEMS[i]["hi"]) / 2 * (ITEMS[i]["val"] - ITEMS[i]["cost"]) for i in rec)
                    if not prof.get("reroll") or free < 4 or rr >= RMAX or RCOST(rr) > .5 * gain or RCOST(rr) > bani * RSHARE or bani < RCOST(rr) * 3: break
                    bani -= RCOST(rr); rr += 1; stock = roll(R); scroll = R.random() < SCROLL_P
                while todo and bani >= todo[0][1] * 1.2:
                    n, c = todo.pop(0); bani -= c; at[n] = online
                    if n in ("UpperGallery", "DeepBasement"): shelves += 2; own.add(n)
                    elif n.startswith("Raft"): shelves += 1
                    else: own.add(n)
                if tool < 2 and frag >= TOOLS[tool][2] and bani >= TOOLS[tool][1] * 1.2: bani -= TOOLS[tool][1]; frag -= TOOLS[tool][2]; tool += 1; at[TOOLS[tool - 1][0]] = online
                for n, c, r in RANKS:
                    if n not in ranks and life >= c and len(rec) >= r: ranks[n] = online
            off = (1440 - per * ses) / per
            passive = (.2 if "Hearth" in own else 0) + (.15 if "SootDuster" in own else 0)
            for p in plasate: p["g"] += off * (1 + passive)
            ev = None; nextev = R.uniform(5, 7)
    return at, ranks, life, online

PROFILES = {
    "Relaxat: 2 x 20 min/zi, usa incuiata, 25% perfecte, fara platouri": dict(sessions=2, minutes=20, door=0, perfect=.25, board=1, boardshare=0, days=30),
    "Pasionat: 2 x 60 min/zi, usa descuiata, 60% perfecte, jumatate in platouri": dict(sessions=2, minutes=60, door=.35, perfect=.6, board=1.8, boardshare=.5, days=30),
    "Pasionat + reimprospateaza stocul": dict(sessions=2, minutes=60, door=.35, perfect=.6, board=1.8, boardshare=.5, days=30, reroll=True),
}
if __name__ == "__main__":
    N = 60
    for name, prof in PROFILES.items():
        runs = [play(s, prof, prof["days"]) for s in range(N)]
        print(f"\n== {name}")
        names = dict(SHELVES + [(a, b) for a, b, _ in TOOLS] + SINKS)
        last = 0
        for n, c in sorted(names.items(), key=lambda x: x[1]):
            xs = sorted(r[0].get(n, 1e9) for r in runs); med = xs[N // 2]
            print(f"{n:17}{c:>10,}  " + ("NEATINS" if med > 1e8 else f"mediana {med/60:5.1f} h online = ziua {med/(prof['sessions']*prof['minutes'])+1:4.1f}   (10%-90%: {xs[N//10]/60:.1f}-{min(xs[N*9//10],99999)/60:.1f} h, pauza {(med-last)/60:4.1f} h)"))
            if med < 1e8: last = med
        for n, _, _ in RANKS:
            xs = sorted(r[1].get(n, 1e9) for r in runs); print(f"  rang {n:15}", "neatins" if xs[N // 2] > 1e8 else f"{xs[N//2]/60:5.1f} h  ziua {xs[N//2]/(prof['sessions']*prof['minutes'])+1:.1f}")
        print(f"  castig median in {prof['days']} zile: {S.median(r[2] for r in runs):,.0f}")
    print("\n== Furt intre doua conturi: banii creati din nimic = 25% - 15% = 10% din produs, o singura data")
