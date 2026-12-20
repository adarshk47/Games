"""Hindi promo video of Master G (vertical 1080x1920 and landscape 1920x1080).

  python tools/promo/make_promo.py plan      scene lengths (durations.json)
  (in puzzle_hub) flutter test test/tool/promo_frames_test.dart --dart-define=PROMO=<work folder>
  python tools/promo/make_promo.py video     cards, scenes, music, final files

The screens are the real app, recorded frame by frame by the Flutter test.
"""
import json
import os
import subprocess
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
WORK = os.path.join(ROOT, 'puzzle_hub', 'build', 'promo')
OUT = os.path.join(ROOT, 'Promo video')
sys.path.insert(0, os.path.join(HERE, '..', 'icon'))
import make_icon as ico  # noqa: E402

FPS = 30
LENGTH = dict(intro=2.6, home=3.2, raja=6.6, four=4.0, sol=3.4, nono=4.2, water=4.0, biz=4.6, block=4.2, brain=4.4, outro=3.4)
# id, voice line (for a recording), title, second line
SCENES = [
    ('intro', 'मास्टर जी! एक ऐप में सत्ताईस मज़ेदार गेम।', 'Master G', '27 गेम, एक ऐप'),
    ('home', 'अकेले खेलो, या दोस्तों के साथ। अपनी भाषा में।', 'अकेले या दोस्तों के साथ', '13 भाषाओं में'),
    ('raja', 'नया गेम! राजा, मंत्री, चोर, सिपाही। पर्ची उठाओ, चेहरा पढ़ो, और चोर को पकड़ो!', 'राजा मंत्री चोर सिपाही', 'नया गेम: चेहरा पढ़ो, चोर पकड़ो!'),
    ('four', 'चार इन अ रो। चार गोटी एक लाइन में लगाओ, और जीतो।', '4 इन अ रो', 'चार एक लाइन में लगाओ'),
    ('sol', 'सॉलिटेयर। ताश का सदाबहार खेल।', 'सॉलिटेयर', 'ताश का सदाबहार खेल'),
    ('nono', 'नोनोग्राम। नंबर देखो, और छिपी तस्वीर बनाओ।', 'नोनोग्राम', 'नंबरों से छिपी तस्वीर'),
    ('water', 'वॉटर कनेक्ट। पाइप घुमाओ, और पानी पहुँचाओ।', 'वॉटर कनेक्ट', 'पाइप घुमाओ, पानी पहुँचाओ'),
    ('biz', 'बिज़नेस में अब जैकपॉट, सौदे, और ताज़ा ख़बरें।', 'बिज़नेस', 'जैकपॉट, सौदे और ख़बरें'),
    ('block', 'ब्लॉक पज़ल में वाइल्ड कार्ड! अपना ब्लॉक खुद बनाओ।', 'ब्लॉक पज़ल', 'अपना ब्लॉक खुद बनाओ'),
    ('brain', 'और रोज़ के पाँच छोटे टेस्ट से देखो, अपने दिमाग़ की उम्र।', 'दिमाग़ की उम्र', 'रोज़ 5 छोटे टेस्ट'),
    ('outro', 'मास्टर जी! प्ले स्टोर से आज ही डाउनलोड करो।', 'Master G', 'Play Store से मुफ़्त डाउनलोड करो'),
]
CARDS = ('intro', 'outro')
# width, height, screen box (x, y, w, h)
FORMATS = {'vertical': (1080, 1920, (200, 372, 680, 1471)), 'landscape': (1920, 1080, (1300, 38, 464, 1004))}
FONT = "font-family=\"'Nirmala UI','Segoe UI',sans-serif\" font-weight=\"800\""


def run(*a):
    r = subprocess.run(a, capture_output=True, text=True, encoding='utf-8', errors='replace')
    if r.returncode:
        raise SystemExit(f'{a[0]} failed:\n{r.stderr[-2500:]}')
    return r.stdout


def seconds(f):
    return float(run('ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', f))


def vo(id_):
    """Optional voice line of a scene: vo_<scene>.(mp3|wav|m4a) in [WORK]."""
    return next((f for f in (os.path.join(WORK, f'vo_{id_}.{e}') for e in ('mp3', 'wav', 'm4a')) if os.path.exists(f)), None)


def plan():
    """Scene lengths: the usual ones, longer when a voice line needs it."""
    os.makedirs(WORK, exist_ok=True)
    dur = {i: round(max(LENGTH[i], seconds(vo(i)) + .45 if vo(i) else 0), 2) for i, *_ in SCENES}
    json.dump(dur, open(os.path.join(WORK, 'durations.json'), 'w'))
    print(dur, 'total', round(sum(dur.values()), 1))


def fit(text, size, width):
    """Font size that keeps [text] about inside [width] pixels."""
    return min(size, int(width / (0.41 * len(text))))


def card(kind, id_, title, sub):
    w, h, (x, y, sw, sh) = FORMATS[kind]
    bg = f'<g transform="translate({w / 2} {h / 2}) scale({max(w, h) / 1000}) translate(-512 -512)">{ico.BG}</g>'
    gold = 'fill="url(#gold)" stroke="#2A0E4F" stroke-width="10" paint-order="stroke"'
    if id_ in CARDS:
        k = .62 if kind == 'vertical' else .5
        cy = h * (.40 if kind == 'vertical' else .36)
        ty = h * (.70 if kind == 'vertical' else .80)
        body = (ico.scaled(ico.RAJA, k * 1.25, w / 2, cy) +
                f'<text x="{w / 2}" y="{ty}" text-anchor="middle" font-size="150" font-family="Segoe UI Black" {gold}>{title}</text>'
                f'<text x="{w / 2}" y="{ty + 110}" text-anchor="middle" {FONT} font-size="{fit(sub, 66, w * .9)}" fill="#fff">{sub}</text>')
    else:
        b = 16
        phone = f'<g filter="url(#sh)"><rect x="{x - b}" y="{y - b}" width="{sw + 2 * b}" height="{sh + 2 * b}" rx="62" fill="#120626" stroke="#FFD369" stroke-width="5"/></g>'
        if kind == 'vertical':
            body = phone + (f'<text x="{w / 2}" y="180" text-anchor="middle" {FONT} font-size="{fit(title, 96, 980)}" {gold}>{title}</text>'
                            f'<text x="{w / 2}" y="290" text-anchor="middle" {FONT} font-size="{fit(sub, 56, 980)}" fill="#fff">{sub}</text>')
        else:
            body = phone + (f'<text x="90" y="500" {FONT} font-size="{fit(title, 120, 1130)}" {gold}>{title}</text>'
                            f'<text x="94" y="630" {FONT} font-size="{fit(sub, 64, 1130)}" fill="#fff">{sub}</text>' + ico.scaled(ico.RAJA, .22, 190, 190) +
                            '<text x="320" y="215" font-size="76" font-family="Segoe UI Black" fill="#fff">Master G</text>')
    f = os.path.join(WORK, f'card_{kind}_{id_}.png')
    ico.render(ico.svg(bg + body, w, h), w, h).convert('RGB').save(f)
    return f


def video():
    dur = json.load(open(os.path.join(WORK, 'durations.json')))
    os.makedirs(OUT, exist_ok=True)
    total = sum(dur.values())
    for kind, (w, h, (x, y, sw, sh)) in FORMATS.items():
        if len(sys.argv) > 2 and kind not in sys.argv[2:]:
            continue
        # White rounded shape = the visible part of the phone screen.
        mask = os.path.join(WORK, f'mask_{kind}.png')
        from PIL import ImageDraw
        m = Image.new('L', (sw * 4, sh * 4), 0)
        ImageDraw.Draw(m).rounded_rectangle((0, 0, sw * 4 - 1, sh * 4 - 1), 46 * 4, fill=255)
        m.resize((sw, sh), Image.LANCZOS).save(mask)
        parts = []
        for id_, _, title, sub in SCENES:
            c, d, p = card(kind, id_, title, sub), dur[id_], os.path.join(WORK, f'{kind}_{id_}.mp4')
            enc = ['-t', f'{d}', '-r', str(FPS), '-c:v', 'libx264', '-preset', 'medium', '-crf', '17', '-pix_fmt', 'yuv420p', p]
            fade = f'fade=t=in:d=0.2,fade=t=out:st={d - 0.2:.2f}:d=0.2'
            if id_ in CARDS:
                z = f"[0:v]scale={w * 2}:-2,zoompan=z='1+0.0006*on':x='iw/2-iw/zoom/2':y='ih/2-ih/zoom/2':d=1:s={w}x{h}:fps={FPS},{fade}[v]"
                run('ffmpeg', '-y', '-loop', '1', '-framerate', str(FPS), '-i', c, '-filter_complex', z, '-map', '[v]', *enc)
            else:
                frames = os.path.join(WORK, 'frames', id_, '%04d.png')
                run('ffmpeg', '-y', '-loop', '1', '-framerate', str(FPS), '-i', c, '-framerate', str(FPS), '-i', frames, '-loop', '1', '-i', mask, '-filter_complex',
                    f'[1:v]scale={sw}:{sh}:flags=lanczos,format=rgba[s];[2:v]format=gray[m];[s][m]alphamerge[p];[0:v][p]overlay={x}:{y}:eof_action=repeat,{fade}[v]',
                    '-map', '[v]', *enc)
            parts.append(p)
            if kind == 'vertical' and id_ not in CARDS:
                shots = os.path.join(ROOT, 'puzzle_hub', 'store_assets', 'screens_3.3.0_hi')
                os.makedirs(shots, exist_ok=True)
                run('ffmpeg', '-y', '-ss', f'{d * .62:.2f}', '-i', p, '-frames:v', '1', '-update', '1', os.path.join(shots, f'{len(parts) - 1:02d}_{id_}.png'))
        lst = os.path.join(WORK, f'{kind}.txt')
        open(lst, 'w', encoding='utf-8').write(''.join(f"file '{p.replace(os.sep, '/')}'\n" for p in parts))
        silent = os.path.join(WORK, f'{kind}_silent.mp4')
        run('ffmpeg', '-y', '-f', 'concat', '-safe', '0', '-i', lst, '-c', 'copy', silent)
        # Our own music and sounds; voice lines, when recorded, duck the music.
        sfx = os.path.join(ROOT, 'puzzle_hub', 'assets', 'audio', 'sfx_v3')
        args, chain, voices, hits, t = [], [], [], [], 0.0

        def add(f, at, vol, out):
            k = len(args) // 2 + 2
            args.extend(['-i', f])
            chain.append(f'[{k}:a]aformat=sample_rates=48000:channel_layouts=stereo,volume={vol},adelay={int(at * 1000)}:all=1[x{k}]')
            out.append(f'[x{k}]')

        for id_, *_rest in SCENES:
            add(os.path.join(sfx, 'celebrate.wav' if id_ in CARDS else 'swoosh.wav'), t, .5, hits)
            if vo(id_):
                add(vo(id_), t + .2, 1.6, voices)
            t += dur[id_]
        fmt = 'aformat=sample_rates=48000:channel_layouts=stereo'
        chain.append(f'[1:a]{fmt},atrim=0:{total},volume=0.8,afade=t=out:st={total - 1.5}:d=1.5[mu]')
        base = '[mu]'
        if voices:
            chain.append(''.join(voices) + f'amix=inputs={len(voices)}:normalize=0,apad,atrim=0:{total},asplit[vo][key]')
            chain.append('[mu][key]sidechaincompress=threshold=0.03:ratio=6:attack=60:release=350[duck]')
            base = '[duck][vo]'
        n = len(hits) + (2 if voices else 1)
        chain.append(base + ''.join(hits) + f'amix=inputs={n}:normalize=0:duration=longest,atrim=0:{total},alimiter=limit=0.95[out]')
        final = os.path.join(OUT, f'MasterG_3.3.0_Hindi_{kind}.mp4')
        run('ffmpeg', '-y', '-i', silent, '-stream_loop', '-1', '-i', os.path.join(ROOT, 'puzzle_hub', 'assets', 'audio', 'music_main.wav'), *args, '-filter_complex', ';'.join(chain),
            '-map', '0:v', '-map', '[out]', '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', '-t', f'{total}', final)
        print(final, seconds(final), 's', os.path.getsize(final) // 1024, 'KB')


if __name__ == '__main__':
    {'plan': plan, 'video': video}[sys.argv[1]]()
