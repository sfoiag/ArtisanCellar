"""Machetele ferestrelor noi -> design/machete.html. Rulare: python design/build.py"""
import pathlib
CSS = """
@import url('https://fonts.googleapis.com/css2?family=Fredoka+One&family=Merriweather:wght@700&family=Montserrat:wght@600&display=swap');
*{box-sizing:border-box;margin:0}body{background:#1d1410;color:#FAF0DC;font:600 16px Montserrat;padding:28px;width:1340px}
h2{font:400 26px 'Fredoka One';margin:34px 0 6px}p.n{color:#d9c3a0;margin-bottom:12px;max-width:1200px;line-height:1.45}
.st{position:relative;overflow:hidden;border-radius:14px;background:radial-gradient(ellipse at 50% 35%,#a4683f,#5b3320 55%,#2b1710);font-family:'Fredoka One'}
.st:before{content:'';position:absolute;inset:0;background:repeating-linear-gradient(0deg,#0002 0 2px,transparent 2px 34px),repeating-linear-gradient(90deg,#0001 0 2px,transparent 2px 78px)}
.pc{width:1280px;height:720px}.ph{width:844px;height:390px}
.st>*{position:absolute}
.win{background:linear-gradient(#FFF7E6,#EAD9B5);border:3px solid #3D2516;border-radius:18px;color:#3D2516;box-shadow:0 10px 26px #0009;padding:0}
.win:before{content:'';position:absolute;inset:7px;border:1.5px solid #D4A537a8;border-radius:13px;pointer-events:none}
.win>*{position:absolute}.tt{font:700 30px Merriweather;left:0;right:0;text-align:center}
.x{background:#9C4A3A;color:#FAF0DC;border:2.5px solid #3D2516;border-radius:12px;display:grid;place-items:center}
.tabs{display:flex;gap:10px}.tab{flex:1;border:2.5px solid #3D2516;border-radius:12px;background:#6E472B;color:#FAF0DC;display:grid;place-items:center}
.tab.on{background:#C87D55}
.g{display:grid;gap:12px}.c{position:relative;background:linear-gradient(#FFF9EC,#EAD9B5);border:1.5px solid #6E472B;border-radius:14px;display:flex;align-items:center;gap:14px;padding:12px}
.ic{flex:none;border-radius:12px;background:linear-gradient(#6E2E2A,#35141A);border:2px solid #D4A537;display:grid;place-items:center}
.tx{flex:1;min-width:0}.nm{font-size:21px}.ds{font:600 14px/1.3 Montserrat;color:#6E472B;margin-top:3px}
.b{flex:none;border:2.5px solid #3D2516;border-radius:13px;color:#FAF0DC;display:grid;place-items:center;text-align:center;padding:0 6px;background:#586F55;font-size:18px}
.b.no{background:#5C574E}.b.own{background:none;border:none;color:#586F55}.b.cu{background:#C87D55}
.sw{flex:none;border-radius:12px;border:2px solid #D4A537;display:grid;grid-template-rows:2fr 1fr 1fr;overflow:hidden}
.wood{background:linear-gradient(#8A5C38,#6E472B);border:2.5px solid #3D2516;border-radius:12px;color:#FAF0DC;display:flex;align-items:center;padding:0 12px}
.rk{background:#3D2516;border:2px solid #D4A537;border-radius:9px;overflow:hidden;color:#FAF0DC}
.rk i{position:absolute;inset:0 auto 0 0;background:linear-gradient(#F2C14E,#C87D55)}.rk b{position:absolute;inset:0;display:flex;justify-content:space-between;align-items:center;padding:0 9px;font-weight:400;text-shadow:0 1px 2px #000b}
.gh{border:2px dashed #fff7;border-radius:50%;display:grid;place-items:center;color:#fff9;font-size:13px;text-align:center}
.par{background:linear-gradient(#FFF7E6,#EAD9B5);border:3px solid #3D2516;border-radius:11px;color:#3D2516;display:flex;align-items:center;justify-content:center;gap:10px}
"""
def box(x, y, w, h, extra=""): return f"left:{x}px;top:{y}px;width:{w}px;height:{h}px;{extra}"
MIC = [("🔥", "Vatră cu Jar", "Maturare +20%", "own"), ("⛲", "Fântână cu Mușchi", "În Ceață Umedă: șansă x2 la Mucegai Albastru", "15.000"), ("🎐", "Clopoței de Cupru", "În Curent Rece: șansă x2 la Înghețat", "!120.000")]
SPI = [("🌑", "Spiriduș de Funingine", "Maturare +15%", "own"), ("🏮", "Gnom cu Felinar", "Alungă un hoț la 90 s", "!1.500.000"), ("🧈", "Podea cu Unt", "Hoții alunecă 2 s", "own"), ("🐝", "Stup de Albine", "Alungă un hoț la 60 s", "35.000")]
TEM = [(("#A5654A", "#5A3322", "#7A4A2E"), "Pivnița Clasică", "Cărămidă, nuc și alamă", "use"), (("#66755A", "#4A4A2E", "#6B5A3E"), "Pădurea Fermecată", "Mușchi și lumini calde", "on"), (("#EDE8DE", "#E0B55A", "#D8CFC0"), "Marmură Albă", "Marmură cu fire de aur", "!4.000.000"), (("#433C4C", "#FF7A3A", "#3B3544"), "Obsidian Vulcanic", "Piatră neagră cu lavă", "!20.000.000")]
def btn(s, w, h, f):
    st = f"width:{w}px;height:{h}px;font-size:{f}px"
    if s == "own": return f'<div class="b own" style="{st}">✔ Cumpărat</div>'
    if s == "on": return f'<div class="b own" style="{st}">✔ Activă</div>'
    if s == "use": return f'<div class="b cu" style="{st}">Folosește</div>'
    return f'<div class="b {"no" if s[0] == "!" else ""}" style="{st}">{s.strip("!")} 💰</div>'
def card(it, ic, bw, bh, f, nm, ds):
    a, n, d, s = it
    art = f'<div class="sw" style="width:{ic}px;height:{ic}px">' + "".join(f'<div style="background:{c}"></div>' for c in a) + "</div>" if isinstance(a, tuple) else f'<div class="ic" style="width:{ic}px;height:{ic}px;font-size:{ic*.55:.0f}px">{a}</div>'
    return f'<div class="c">{art}<div class="tx"><div class="nm" style="font-size:{nm}px">{n}</div><div class="ds" style="font-size:{ds}px">{d}</div></div>{btn(s, bw, bh, f)}</div>'
TABS = ["🔥 Microclimat", "🏮 Spirite & Capcane", "🎨 Tematici"]
def tabs(on, pos, f): return f'<div class="tabs" style="{pos};font-size:{f}px">' + "".join(f'<div class="tab {"on" if i == on else ""}">{t}</div>' for i, t in enumerate(TABS)) + "</div>"
def pcwin(on, items):
    h = 560; cards = "".join(card(i, 86 if len(items) < 4 else 66, 190, 56, 19, 22, 15) for i in items)
    return f'<div class="win" style="{box(290, 70, 700, h)}"><div class="tt" style="top:18px">Pivnița mea</div><div class="x" style="{box(632, 16, 50, 46)}font-size:22px">X</div>{tabs(on, box(40, 76, 620, 46), 17)}<div class="g" style="{box(28, 138, 644, 400)}grid-auto-rows:{124 if len(items) < 4 else 91}px">{cards}</div></div>'
def phwin(on, items):
    cards = "".join(card(i, 58, 122, 50, 14, 16, 12) for i in items)
    return f'<div class="win" style="{box(52, 12, 740, 366)}"><div class="tt" style="top:10px;font-size:22px">Pivnița mea</div><div class="x" style="{box(680, 10, 48, 48)}font-size:20px">X</div>{tabs(on, box(20, 60, 700, 48), 16)}<div class="g" style="{box(20, 120, 700, 232)}grid-template-columns:1fr 1fr;grid-auto-rows:110px">{cards}</div></div>'
def rank(pos, f, name, pct, nxt): return f'<div class="rk" style="{pos}"><i style="width:{pct}%"></i><b style="font-size:{f}px"><span>{name}</span><span>{nxt}</span></b></div>'
MENU = [("📖", "Jurnal"), ("📜", "Rețete"), ("🧺", "Caravana"), ("🍇", "Platouri"), ("🏛️", "Pivnița mea"), ("🏡", "Vecini")]
def pchud():
    side = "".join(f'<div class="wood" style="{box(16, 300 + i * 48, 168, 41)}font-size:17px;{"background:linear-gradient(#e09a6d,#C87D55)" if i == 4 else ""}">{a}&nbsp; {b}</div>' for i, (a, b) in enumerate(MENU))
    return side + f'<div class="wood" style="{box(16, 612, 190, 52)}font-size:24px">💰&nbsp; 412.800</div><div class="wood" style="{box(216, 612, 52, 52)}font-size:24px;padding:0 11px">🎵</div>' + rank(box(16, 672, 252, 30), 14, "Artizan", 38, "Maestru · 1M") + f'<div class="par" style="{box(1040, 640, 224, 52)}font-size:15px">Caravana sosește în <span style="color:#C87D55;font-size:24px">2:41</span></div>'
def phhud():
    cells = "".join(f'<div class="wood" style="{box(14 + (i % 3) * 58, 132 + (i // 3) * 58, 52, 52)}padding:0;justify-content:center;font-size:25px;{"background:linear-gradient(#e09a6d,#C87D55)" if i == 4 else ""}">{a}</div>' for i, (a, b) in enumerate(MENU))
    hot = "".join(f'<div class="par" style="{box(346 + i * 54, 328, 48, 52)}font-size:22px">{e}</div>' for i, e in enumerate("🍓🥒🧀"))
    return f'<div class="gh" style="{box(14, 8, 130, 40)}border-radius:20px">butoane Roblox</div><div class="wood" style="{box(14, 56, 168, 40)}font-size:20px">💰&nbsp; 412.800</div>' + rank(box(14, 101, 168, 24), 11.5, "Artizan", 38, "Maestru · 1M") + cells + hot + f'<div class="par" style="{box(640, 10, 190, 44)}font-size:13px">Caravana în <span style="color:#C87D55;font-size:21px">2:41</span></div><div class="gh" style="{box(40, 262, 112, 112)}">mers</div><div class="gh" style="{box(730, 284, 88, 88)}">săritură</div>'
def shoprow(e, n, d, b, k=1): return f'<div class="c" style="padding:8px 12px"><div class="ic" style="width:{64*k}px;height:{64*k}px;font-size:{34*k}px;{"background:linear-gradient(#54406E,#2B2040)" if e == "📜" else ""}">{e}</div><div class="tx"><div class="nm" style="font-size:{20*k}px">{n}</div><div class="ds" style="font-size:{14*k if k==1 else 12}px">{d}</div></div>{b}</div>'
def shop(w, pos, k):
    bw, bh = (170, 48) if k == 1 else (124, 48)
    b = lambda t, c="": f'<div class="b {c}" style="width:{bw}px;height:{bh}px;font-size:{18 if k==1 else 15}px">{t} 💰</div>'
    head = f'<div class="c" style="padding:8px 12px"><div class="tx"><div class="nm" style="font-size:{22*k}px">Marfă nouă în 2:41</div><div class="ds" style="font-size:{14 if k==1 else 12}px">Reîmprospătat de 2 ori · prețul revine la 500 la următoarea Caravană</div></div><div class="b cu" style="width:{250 if k==1 else 206}px;height:{54 if k==1 else 50}px;font-size:{17 if k==1 else 15}px">🔄 Reîmprospătează<br>2.000 💰</div></div>'
    rows = shoprow("📜", "Pergament Sigilat", "Ascunde o rețetă pe care nu o ai încă", b("2.500"), k) + shoprow("🍓", "Dulceață de Căpșuni", "Stoc: 10 · maturare 30s · valoare ~18", b("10"), k) + shoprow("🍯", "Miere de Flori", "Stoc: 3 · maturare 15m · valoare ~560", b("220"), k)
    H = 560 if k == 1 else 366
    return f'<div class="win" style="{pos}"><div class="tt" style="top:{16 if k==1 else 9}px;font-size:{30 if k==1 else 22}px">Marfa Caravanei</div><div class="x" style="{box(w-64, 10, 48, 48)}font-size:21px">X</div><div class="g" style="{box(24, 76 if k==1 else 64, w-48, H-96)}grid-auto-rows:{98 if k==1 else 68}px;gap:{12 if k==1 else 8}px">{head}{rows}</div></div>'
def sec(t, n, body): return f"<h2>{t}</h2><p class=n>{n}</p>{body}"
st = lambda cls, c: f'<div class="st {cls}">{c}</div>'
html = f"<!doctype html><meta charset=utf-8><title>Artisan Cellar – machete</title><style>{CSS}</style>" + "".join([
 sec("1. Ecranul principal, pe PC", "Bara de rang stă sub bani: rangul tău, cât ai până la următorul și ce îți cere. Butonul nou din meniu e „Pivnița mea”.", st("pc", pchud())),
 sec("2. Ecranul principal, pe telefon", "Banii, rangul și meniul urcă în stânga-sus, ca să nu stea sub degetul de mers. Meniul are doar simboluri, de minimum 52 px.", st("ph", phhud())),
 sec("3. Pivnița mea · Microclimat (PC)", "Verde = îl poți cumpăra, gri = nu ai destui bani. Simbolurile sunt provizorii: în joc apar obiectele 3D.", st("pc", pcwin(0, MIC))),
 sec("4. Pivnița mea · Spirite & Capcane (PC)", "", st("pc", pcwin(1, SPI))),
 sec("5. Pivnița mea · Tematici (PC)", "Temele cumpărate se schimbă gratuit, oricând. Cele trei culori sunt pereții, lemnul și podeaua.", st("pc", pcwin(2, TEM))),
 sec("6. Pivnița mea, pe telefon", "Două coloane, fără derulare. Butoane de minimum 48 px.", st("ph", phwin(1, SPI)) + "<br>" + st("ph", phwin(2, TEM))),
 sec("7. Caravana, cu reîmprospătare și pergament (PC)", "Butonul arată prețul următor: 500, 1.000, 2.000... Pergamentul apare rar, primul în listă.", st("pc", shop(700, box(290, 70, 700, 560), 1))),
 sec("8. Caravana, pe telefon", "", st("ph", shop(740, box(52, 12, 740, 366), .8))),
 sec("9. Tablourile", "Floris van Dyck (deasupra șemineului), Clara Peeters și Alexander Adriaenssen (de o parte și de alta a ușii).", "".join(f'<img src="../assets/paintings/{n}.png" style="width:410px;margin-right:12px;border:10px solid #D4A537">' for n in ("van_dyck", "peeters", "adriaenssen"))),
])
pathlib.Path(__file__).with_name("machete.html").write_text(html, encoding="utf-8")
