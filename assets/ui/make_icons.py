# Génère les icônes SVG de l'interface (128×128, style cartoon à contour épais).
# Les PNG sont rendus par render_icons.js. Les mêmes SVG sont dans le fichier Figma.
import math, pathlib

INK = "#071A2E"
S = f'stroke="{INK}" stroke-width="6" stroke-linejoin="round" stroke-linecap="round"'
HI = 'fill="#FFFFFF" fill-opacity="0.45"'  # reflet

def svg(body):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">{body}</svg>'

def star(cx, cy, r1, r2, n=5, rot=-90):
    pts = []
    for i in range(n * 2):
        r = r1 if i % 2 == 0 else r2
        a = math.radians(rot + i * 180 / n)
        pts.append(f"{cx + r * math.cos(a):.1f},{cy + r * math.sin(a):.1f}")
    return " ".join(pts)

def gear(cx, cy, r_out, r_in, teeth=8):
    pts = []
    step = 360 / teeth
    for i in range(teeth):
        a0 = i * step
        for a, r in ((a0 - step * 0.22, r_in), (a0 - step * 0.13, r_out), (a0 + step * 0.13, r_out), (a0 + step * 0.22, r_in)):
            t = math.radians(a)
            pts.append(f"{cx + r * math.cos(t):.1f},{cy + r * math.sin(t):.1f}")
    return " ".join(pts)

ICONS = {
    "home": f'''<path d="M64 14 L114 58 L100 58 L100 112 L28 112 L28 58 L14 58 Z" fill="#FFF3D6" {S}/>
<path d="M64 14 L114 58 L96 58 L64 30 L32 58 L14 58 Z" fill="#FF7A6B" {S}/>
<rect x="52" y="76" width="24" height="36" rx="4" fill="#3BA4F0" {S}/>
<rect x="36" y="66" width="12" height="12" rx="2" fill="#7FD8FF" stroke="{INK}" stroke-width="4"/>''',
    "bag": f'''<path d="M44 34 C44 14 84 14 84 34" fill="none" {S}/>
<rect x="22" y="32" width="84" height="80" rx="18" fill="#F5A623" {S}/>
<rect x="38" y="64" width="52" height="34" rx="8" fill="#D9821A" {S}/>
<path d="M38 74 L90 74" {S}/>
<rect x="32" y="40" width="22" height="10" rx="5" {HI}/>''',
    "gift": f'''<rect x="18" y="52" width="92" height="60" rx="8" fill="#FF6FA8" {S}/>
<rect x="12" y="36" width="104" height="22" rx="6" fill="#FF8DBB" {S}/>
<rect x="54" y="36" width="20" height="76" fill="#FFD84D" {S}/>
<path d="M64 36 C50 14 30 18 38 32 C42 38 56 37 64 36 C72 37 86 38 90 32 C98 18 78 14 64 36 Z" fill="#FFD84D" {S}/>''',
    "book": f'''<path d="M64 26 C50 16 30 16 16 22 L16 106 C30 100 50 100 64 110 Z" fill="#3BA4F0" {S}/>
<path d="M64 26 C78 16 98 16 112 22 L112 106 C98 100 78 100 64 110 Z" fill="#5BC0FF" {S}/>
<path d="M30 52 C38 44 48 44 54 52 C48 60 38 60 30 52 Z M30 52 L24 46 L24 58 Z" fill="#FFD84D" stroke="{INK}" stroke-width="4" stroke-linejoin="round"/>
<path d="M76 46 L100 46 M76 58 L100 58 M76 70 L94 70" stroke="{INK}" stroke-width="4" stroke-linecap="round"/>''',
    "upgrade": f'''<path d="M64 12 L112 62 L84 62 L84 114 L44 114 L44 62 L16 62 Z" fill="#5BD16A" {S}/>
<path d="M64 26 L94 56 L76 56 L76 70 L52 70 L52 56 L34 56 Z" {HI}/>''',
    "food": f'''<rect x="30" y="34" width="68" height="80" rx="12" fill="#FF9F43" {S}/>
<rect x="24" y="18" width="80" height="22" rx="8" fill="#3BA4F0" {S}/>
<path d="M44 74 C52 64 66 64 72 74 C66 84 52 84 44 74 Z M44 74 L36 66 L36 82 Z" fill="#FFF3D6" stroke="{INK}" stroke-width="4" stroke-linejoin="round"/>
<circle cx="84" cy="60" r="5" fill="#FFD84D" stroke="{INK}" stroke-width="3"/><circle cx="80" cy="96" r="4" fill="#FFD84D" stroke="{INK}" stroke-width="3"/>
<rect x="38" y="42" width="8" height="24" rx="4" {HI}/>''',
    "coral": f'''<path d="M58 114 L58 80 C58 66 40 66 36 50 L36 30 M36 50 C30 44 20 44 18 30 M58 80 C66 64 86 70 90 50 L90 24 M90 50 C98 46 106 40 108 30 M70 114 L70 92 C76 86 90 90 96 78"
 fill="none" stroke="{INK}" stroke-width="22" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M58 114 L58 80 C58 66 40 66 36 50 L36 30 M36 50 C30 44 20 44 18 30 M58 80 C66 64 86 70 90 50 L90 24 M90 50 C98 46 106 40 108 30 M70 114 L70 92 C76 86 90 90 96 78"
 fill="none" stroke="#FF6F7D" stroke-width="10" stroke-linecap="round" stroke-linejoin="round"/>''',
    "scroll": f'''<path d="M30 20 L98 20 C108 20 108 36 98 36 L98 104 C98 114 86 114 86 104 L86 100 L18 100 L18 104 C18 114 30 114 30 104 Z" fill="#FFE7B0" {S}/>
<path d="M30 20 C20 20 20 36 30 36 L30 104" fill="none" {S}/>
<path d="M44 46 L84 46 M44 62 L84 62 M44 78 L72 78" stroke="#B5760E" stroke-width="6" stroke-linecap="round"/>''',
    "visit": f'''<circle cx="44" cy="44" r="20" fill="#5BC0FF" {S}/>
<path d="M12 108 C12 80 76 80 76 108 Z" fill="#3BA4F0" {S}/>
<circle cx="86" cy="50" r="18" fill="#7BE08A" {S}/>
<path d="M60 108 C62 86 114 84 116 108 Z" fill="#5BD16A" {S}/>''',
    "shop": f'''<path d="M22 44 L106 44 L98 114 L30 114 Z" fill="#9B6BFF" {S}/>
<path d="M46 52 L46 34 C46 12 82 12 82 34 L82 52" fill="none" {S}/>
<polygon points="{star(64, 82, 20, 9)}" fill="#FFD84D" stroke="{INK}" stroke-width="4" stroke-linejoin="round"/>''',
    "gear": f'''<polygon points="{gear(64, 64, 52, 40)}" fill="#AFC3D6" {S}/>
<circle cx="64" cy="64" r="16" fill="#3E5A75" {S}/>''',
    "coin": f'''<circle cx="64" cy="64" r="50" fill="#FFC531" {S}/>
<circle cx="64" cy="64" r="34" fill="#FFD84D" stroke="#C98A0B" stroke-width="5"/>
<polygon points="{star(64, 64, 22, 10)}" fill="#F5A623" stroke="#C98A0B" stroke-width="4" stroke-linejoin="round"/>
<path d="M34 40 C40 30 50 24 60 22" fill="none" stroke="#FFFFFF" stroke-opacity="0.7" stroke-width="7" stroke-linecap="round"/>''',
    "pearl": f'''<circle cx="64" cy="64" r="48" fill="#EEE6FF" {S}/>
<circle cx="72" cy="72" r="34" fill="#D7C8FF"/>
<circle cx="64" cy="64" r="48" fill="none" {S}/>
<ellipse cx="48" cy="44" rx="14" ry="9" transform="rotate(-35 48 44)" fill="#FFFFFF"/>''',
}

out = pathlib.Path(__file__).parent / "icons"
for name, body in ICONS.items():
    (out / f"{name}.svg").write_text(svg(body))
print(len(ICONS), "icônes")
