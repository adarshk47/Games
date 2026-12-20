"""Master G app icon: the "Raja dice" (white dice, crown, curly moustache).

Draws SVG, renders it with headless Edge/Chrome and writes every icon file:
  python tools/icon/make_icon.py
then, in puzzle_hub:  dart run flutter_launcher_icons
"""
import os
import subprocess
import sys
import tempfile

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
HUB = os.path.join(HERE, '..', '..', 'puzzle_hub')
BROWSERS = [r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe', r'C:\Program Files\Microsoft\Edge\Application\msedge.exe',
            r'C:\Program Files\Google\Chrome\Application\chrome.exe']

DEFS = '''<defs>
<radialGradient id="bg" cx="50%" cy="42%" r="78%"><stop offset="0" stop-color="#FF5FA8"/><stop offset=".45" stop-color="#B026D9"/><stop offset="1" stop-color="#3A0CA3"/></radialGradient>
<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFF3A6"/><stop offset=".45" stop-color="#FFC928"/><stop offset="1" stop-color="#F08A00"/></linearGradient>
<linearGradient id="face" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#EFE6FF"/></linearGradient>
<radialGradient id="ruby" cx="38%" cy="30%" r="75%"><stop offset="0" stop-color="#FF8A8A"/><stop offset=".5" stop-color="#E11D48"/><stop offset="1" stop-color="#8F0A2C"/></radialGradient>
<linearGradient id="hair" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#5B2A86"/><stop offset="1" stop-color="#2A0E4F"/></linearGradient>
<filter id="sh" x="-30%" y="-30%" width="160%" height="170%"><feDropShadow dx="0" dy="22" stdDeviation="20" flood-color="#1B0140" flood-opacity=".55"/></filter>
</defs>'''

CROWN = 'M262 398 L206 196 Q204 178 222 188 L372 292 L496 106 Q512 88 528 106 L652 292 L802 188 Q820 178 818 196 L762 398 Q512 450 262 398 Z'
# One half of the moustache (the other is mirrored at x = 512).
TACHE = ('M512 716 C470 676 396 676 352 726 C326 756 292 760 280 732 C272 712 284 694 302 694 '
         'C262 668 216 706 232 762 C250 824 340 834 408 800 C456 776 492 770 512 776 Z')


def rays(op='.10'):
    import math
    out = []
    for i in range(12):
        a, b = math.radians(i * 30 - 7), math.radians(i * 30 + 7)
        out.append(f'M512 520 L{512 + 1100 * math.cos(a):.0f} {520 + 1100 * math.sin(a):.0f} L{512 + 1100 * math.cos(b):.0f} {520 + 1100 * math.sin(b):.0f} Z')
    return f'<path d="{" ".join(out)}" fill="#fff" opacity="{op}"/>'


BG = '<rect width="1024" height="1024" fill="url(#bg)"/>' + rays()

RAJA = f'''<g filter="url(#sh)">
<rect x="212" y="352" width="600" height="576" rx="158" fill="#B79AE8" stroke="#2A0E4F" stroke-width="24"/>
<rect x="212" y="352" width="600" height="540" rx="158" fill="url(#face)"/>
<rect x="212" y="352" width="600" height="576" rx="158" fill="none" stroke="#2A0E4F" stroke-width="24"/>
<path d="{CROWN}" fill="url(#gold)" stroke="#2A0E4F" stroke-width="24" stroke-linejoin="round"/>
<path d="M286 372 Q512 418 738 372" fill="none" stroke="#fff" stroke-opacity=".55" stroke-width="14" stroke-linecap="round"/>
<g fill="url(#gold)" stroke="#2A0E4F" stroke-width="18"><circle cx="214" cy="178" r="36"/><circle cx="810" cy="178" r="36"/></g>
<circle cx="512" cy="104" r="42" fill="url(#ruby)" stroke="#2A0E4F" stroke-width="18"/>
<path d="M512 218 L594 302 L512 386 L430 302 Z" fill="url(#ruby)" stroke="#2A0E4F" stroke-width="16" stroke-linejoin="round"/>
<path d="M482 330 V276 L512 312 L542 276 V330" fill="none" stroke="#fff" stroke-width="17" stroke-linecap="round" stroke-linejoin="round"/>
<g fill="#2A0E4F"><ellipse cx="400" cy="592" rx="58" ry="74"/><ellipse cx="624" cy="592" rx="58" ry="74"/></g>
<g fill="#fff"><circle cx="420" cy="562" r="23"/><circle cx="644" cy="562" r="23"/><circle cx="384" cy="622" r="11"/><circle cx="608" cy="622" r="11"/></g>
<g fill="none" stroke="#2A0E4F" stroke-width="22" stroke-linecap="round"><path d="M334 494 Q392 456 452 488"/><path d="M572 488 Q632 456 690 494"/></g>
<g fill="#FF7FB0" opacity=".75"><ellipse cx="290" cy="664" rx="40" ry="26"/><ellipse cx="734" cy="664" rx="40" ry="26"/></g>
<path d="M452 800 Q512 866 572 800 Z" fill="#E11D48" stroke="#2A0E4F" stroke-width="14" stroke-linejoin="round"/>
<g fill="url(#hair)"><path d="{TACHE}"/><path d="{TACHE}" transform="translate(1024 0) scale(-1 1)"/></g>
</g>'''

MONO = f'''<mask id="m"><rect width="1024" height="1024" fill="#fff"/>
<g fill="#000"><ellipse cx="400" cy="592" rx="58" ry="74"/><ellipse cx="624" cy="592" rx="58" ry="74"/><path d="{TACHE}"/><path d="{TACHE}" transform="translate(1024 0) scale(-1 1)"/>
<path d="M190 392 Q512 470 834 392" fill="none" stroke="#000" stroke-width="26"/><path d="M512 218 L584 296 L512 374 L440 296 Z"/></g></mask>
<g mask="url(#m)" fill="#fff"><rect x="202" y="352" width="620" height="580" rx="160"/><path d="{CROWN}"/><circle cx="214" cy="178" r="36"/><circle cx="810" cy="178" r="36"/><circle cx="512" cy="104" r="42"/></g>'''


def svg(body, w=1024, h=1024):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{DEFS}{body}</svg>'


def scaled(body, k, cx=512, cy=512):
    """[body] around its own centre (512, 506), scaled, at (cx, cy)."""
    return f'<g transform="translate({cx} {cy}) scale({k}) translate(-512 -506)">{body}</g>'


def render(markup, w, h):
    exe = next(b for b in BROWSERS if os.path.exists(b))
    with tempfile.TemporaryDirectory() as d:
        html, png = os.path.join(d, 'i.html'), os.path.join(d, 'i.png')
        with open(html, 'w', encoding='utf-8') as f:
            f.write(f'<body style="margin:0;background:transparent">{markup}</body>')
        subprocess.run([exe, '--headless=new', '--disable-gpu', '--hide-scrollbars', f'--user-data-dir={d}/p', '--default-background-color=00000000',
                        f'--window-size={w},{h}', f'--screenshot={png}', 'file:///' + html.replace('\\', '/')], check=True, capture_output=True, timeout=90)
        im = Image.open(png).convert('RGBA')
        im.load()
    assert im.size == (w, h), im.size
    return im


def main():
    icon = os.path.join(HUB, 'assets', 'icon')
    store = os.path.join(HUB, 'store_assets')
    full = render(svg(BG + scaled(RAJA, .98, 512, 520)), 1024, 1024).convert('RGB')
    full.save(os.path.join(icon, 'app_icon.png'))
    full.resize((256, 256), Image.LANCZOS).save(os.path.join(icon, 'logo_256.png'))
    full.resize((512, 512), Image.LANCZOS).save(os.path.join(store, 'play_icon_512.png'))
    render(svg(BG), 1024, 1024).convert('RGB').save(os.path.join(icon, 'app_icon_background.png'))
    # The adaptive icon is cut to a circle of 90 % of this picture.
    render(svg(scaled(RAJA, .92)), 1024, 1024).save(os.path.join(icon, 'app_icon_foreground.png'))
    render(svg(scaled(MONO, .92)), 1024, 1024).save(os.path.join(icon, 'app_icon_monochrome.png'))
    graphic = (f'<g transform="scale(1 .62) translate(0 -70)">{BG}</g>' + scaled(RAJA, .46, 235, 258) +
               '<g font-family="Segoe UI Black, Arial Black, sans-serif" font-weight="900">'
               '<text x="470" y="225" font-size="118" fill="url(#gold)" stroke="#2A0E4F" stroke-width="10" paint-order="stroke">Master G</text>'
               '<text x="474" y="300" font-size="42" fill="#fff">27 games. One app.</text></g>'
               '<text x="474" y="368" font-size="31" font-family="Nirmala UI, sans-serif" font-weight="700" fill="#FFE9A8">राजा मंत्री · लूडो · बिज़नेस · सुडोकू</text>')
    render(svg(graphic, 1024, 500), 1024, 500).convert('RGB').save(os.path.join(store, 'feature_graphic_1024x500.png'))
    print('icons written')


if __name__ == '__main__':
    sys.exit(main())
