"""Promo videos of Master G, Hindi and English (1080x1920 and 1920x1080).

  python tools/promo/make_promo.py plan hi    scene lengths (durations.json)
  (in puzzle_hub) flutter test test/tool/promo_frames_test.dart --dart-define=PROMO=<work folder> --dart-define=PROMO_LANG=hi
  python tools/promo/make_promo.py video hi [vertical|landscape]

The same with "en". Voice lines are read from vo_<scene>.wav in the work
folder (puzzle_hub/build/promo/<language>). The screens are the real app,
recorded frame by frame by the Flutter test.

PROMO_SET=ad34 makes the 3.4.0 ad instead (Ludo, Raja Mantri, Business and
play nearby without internet; work folder build/promo/ad34_<language>).
"""
import json
import math
import os
import subprocess
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
LANG = sys.argv[2] if len(sys.argv) > 2 else 'hi'
SET = os.environ.get('PROMO_SET', 'v33')
WORK = os.path.join(ROOT, 'puzzle_hub', 'build', 'promo', LANG if SET == 'v33' else f'{SET}_{LANG}')
OUT = os.path.join(ROOT, 'Promo video')
sys.path.insert(0, os.path.join(HERE, '..', 'icon'))
import make_icon as ico  # noqa: E402
import beat  # noqa: E402

FPS = 30
LENGTH = dict(intro=2.6, home=3.2, raja=6.6, four=4.0, sol=3.4, nono=4.2, water=4.0, biz=4.6, block=4.2, brain=4.4, outro=3.4)
# id, voice line, title, second line
SCENES = dict(
    hi=[
        ('intro', 'रुको, स्क्रोल मत करो! ये है मास्टर जी। एक ऐप, सत्ताईस गेम!', 'Master G', '27 गेम, एक ऐप'),
        ('home', 'बोर हो रहे हो? अकेले खेलो, या पूरी गैंग को बुला लो!', 'अकेले या गैंग के साथ', '13 भाषाओं में'),
        ('raja', 'राजा मंत्री चोर सिपाही, अब फ़ोन पर! चेहरा पढ़ो, चोर पकड़ो। सीधा बचपन अनलॉक!', 'राजा मंत्री चोर सिपाही', 'बचपन अनलॉक! चोर पकड़ो'),
        ('four', 'चार गोटी एक लाइन में, और सामने वाला आउट!', '4 इन अ रो', 'चार एक लाइन में, गेम ओवर!'),
        ('sol', 'सॉलिटेयर। फुल चिल मोड!', 'सॉलिटेयर', 'फुल चिल मोड'),
        ('nono', 'नंबर पढ़ो, छिपी तस्वीर निकालो। बड़े दिमाग़ वाली बात!', 'नोनोग्राम', 'नंबरों से छिपी तस्वीर'),
        ('water', 'पाइप घुमाओ, पानी पहुँचाओ। कसम से, सुकून है!', 'वॉटर कनेक्ट', 'पाइप घुमाओ, सुकून पाओ'),
        ('biz', 'बिज़नेस में जैकपॉट, सौदे, और ताज़ा ख़बरें। फुल बॉस वाली फ़ील!', 'बिज़नेस', 'फुल बॉस वाली फ़ील'),
        ('block', 'ब्लॉक पज़ल में वाइल्ड कार्ड! फँस गए? अपना ब्लॉक खुद बनाओ!', 'ब्लॉक पज़ल', 'अपना ब्लॉक खुद बनाओ'),
        ('brain', 'पाँच छोटे टेस्ट दो, और देखो, दिमाग़ की उम्र कितनी निकली!', 'दिमाग़ की उम्र', 'रोज़ 5 छोटे टेस्ट'),
        ('outro', 'मास्टर जी! प्ले स्टोर से अभी डाउनलोड करो। चलो, दिखाओ अपना गेम!', 'Master G', 'Play Store से मुफ़्त डाउनलोड करो'),
    ],
    en=[
        ('intro', 'Wait, stop scrolling! This is Master G. One app, twenty seven games!', 'Master G', '27 games, one app'),
        ('home', 'Bored? Play solo, or bring the whole squad!', 'Solo or with the squad', 'In 13 languages'),
        ('raja', 'Raja Mantri Chor Sipahi, now on your phone! Read the faces, catch the thief. Childhood, unlocked!', 'Raja Mantri Chor Sipahi', 'Read the faces, catch the thief'),
        ('four', 'Four in a row, and it is game over for your rival!', '4 in a Row', 'Line up four. Game over!'),
        ('sol', 'Solitaire. Full chill mode!', 'Solitaire', 'Full chill mode'),
        ('nono', 'Read the numbers, reveal the hidden picture. Big brain energy!', 'Nonogram', 'Big brain energy'),
        ('water', 'Turn the pipes, let the water flow. So satisfying!', 'Water Connect', 'So satisfying'),
        ('biz', 'Business has a jackpot, deals, and breaking news. Total boss mode!', 'Business', 'Total boss mode'),
        ('block', 'Block Puzzle has a wild card! Stuck? Draw your own block!', 'Block Puzzle', 'Stuck? Draw your own block'),
        ('brain', 'Take five quick tests, and see how old your brain plays!', 'Brain Age', '5 quick tests a day'),
        ('outro', 'Master G! Get it on the Play Store now. Come on, show us your game!', 'Master G', 'Free on the Play Store'),
    ],
)[LANG]
# The 3.4.0 ad: three board games and playing nearby without internet.
AD_LENGTH = dict(intro=2.6, ludo=4.6, raja=6.0, biz=4.6, nearby=5.4, premium=4.6, outro=3.4)
AD_SCENES = dict(
    hi=[
        ('intro', 'रुको! लूडो, राजा मंत्री और बिज़नेस, अब एक ही ऐप में!', 'Master G', 'लूडो • राजा मंत्री • बिज़नेस'),
        ('ludo', 'लूडो खेलो, गोटी काटो, और दोस्तों को हराओ!', 'लूडो', 'कंप्यूटर, दोस्त या ऑनलाइन'),
        ('raja', 'राजा मंत्री चोर सिपाही! चेहरा पढ़ो, चोर पकड़ो। अब ऑनलाइन भी!', 'राजा मंत्री चोर सिपाही', 'अब ऑनलाइन भी!'),
        ('biz', 'बिज़नेस में शहर ख़रीदो, सौदे करो। फुल बॉस वाली फ़ील!', 'बिज़नेस', 'शहर ख़रीदो, बॉस बनो'),
        ('nearby', 'इंटरनेट नहीं? कोई बात नहीं! कोड बताओ, पास बैठे दोस्तों के साथ खेलो!', 'बिना इंटरनेट', '4 अंकों का कोड बताओ, खेलो'),
        ('premium', 'और ऐड्स से छुट्टी! सिर्फ़ नौ रुपये में पूरा महीना, एक चाय से भी सस्ता!', '👑 Ads हटाओ', '☕ एक चाय से भी सस्ता!|1 महीना'),
        ('outro', 'मास्टर जी! प्ले स्टोर से मुफ़्त डाउनलोड करो!', 'Master G', 'Play Store से मुफ़्त डाउनलोड करो'),
    ],
    en=[
        ('intro', 'Wait! Ludo, Raja Mantri and Business, all in one free app!', 'Master G', 'Ludo • Raja Mantri • Business'),
        ('ludo', 'Roll the dice, cut their tokens, and beat your friends!', 'Ludo', 'Computer, friends or online'),
        ('raja', 'Raja Mantri Chor Sipahi! Read the faces, catch the thief. Now online too!', 'Raja Mantri Chor Sipahi', 'Now online too!'),
        ('biz', 'In Business, buy cities and make deals. Total boss mode!', 'Business', 'Buy cities, be the boss'),
        ('nearby', 'No internet? No problem! Share a code and play with the friends next to you!', 'No internet? No problem', 'Share a 4-digit code and play'),
        ('premium', 'And no ads, for just nine rupees a month. Cheaper than a cup of tea!', '👑 No ads', '☕ Cheaper than a cup of tea!|a month'),
        ('outro', 'Master G! Download it free on the Play Store!', 'Master G', 'Free on the Play Store'),
    ],
)[LANG]
if SET == 'ad34':
    LENGTH, SCENES = AD_LENGTH, AD_SCENES
CARDS = ('intro', 'premium', 'outro')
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


def on_beat(secs):
    """Scenes last whole beats, so the picture changes with the music."""
    return round(math.ceil(secs / beat.BEAT - .05) * beat.BEAT, 4)


def plan():
    """Scene lengths: the usual ones, longer when a voice line needs it."""
    os.makedirs(WORK, exist_ok=True)
    dur = {i: on_beat(max(LENGTH[i], seconds(vo(i)) + .4 if vo(i) else 0)) for i, *_ in SCENES}
    json.dump(dur, open(os.path.join(WORK, 'durations.json'), 'w'))
    print(dur, 'total', round(sum(dur.values()), 1))


def fit(text, size, width):
    """Font size that keeps [text] about inside [width] pixels."""
    return min(size, int(width / ((0.41 if LANG == 'hi' else 0.56) * len(text))))


def card(kind, id_, title, sub):
    w, h, (x, y, sw, sh) = FORMATS[kind]
    bg = f'<g transform="translate({w / 2} {h / 2}) scale({max(w, h) / 1000}) translate(-512 -512)">{ico.BG}</g>'
    gold = 'fill="url(#gold)" stroke="#2A0E4F" stroke-width="10" paint-order="stroke"'
    if id_ == 'premium':
        # "No ads for ₹9 a month": the price big, the tea cup line below.
        sub, per = sub.split('|')
        v = kind == 'vertical'
        ty, py, my, sy = (h * .26, h * .58, h * .66, h * .80) if v else (h * .20, h * .64, h * .76, h * .91)
        body = (f'<text x="{w / 2}" y="{ty}" text-anchor="middle" {FONT} font-size="{fit(title, 130 if v else 110, w * .9)}" fill="#fff">{title}</text>'
                f'<text x="{w / 2}" y="{py}" text-anchor="middle" font-size="{460 if v else 380}" font-family="Segoe UI Black" {gold}>₹9</text>'
                f'<text x="{w / 2}" y="{my}" text-anchor="middle" {FONT} font-size="{80 if v else 66}" fill="#FFD369">{per}</text>'
                f'<rect x="{w * .07}" y="{sy - (95 if v else 78)}" width="{w * .86}" height="{140 if v else 112}" rx="{70 if v else 56}" fill="#ffffff" fill-opacity=".14" stroke="#FFD369" stroke-width="4"/>'
                f'<text x="{w / 2}" y="{sy}" text-anchor="middle" {FONT} font-size="{fit(sub, 70 if v else 62, w * .8)}" fill="#fff">{sub}</text>')
    elif id_ in CARDS:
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
    music = os.path.join(WORK, 'beat.wav')
    beat.make(music, total, round(dur['outro'] / beat.BEAT))
    for kind, (w, h, (x, y, sw, sh)) in FORMATS.items():
        if len(sys.argv) > 3 and kind not in sys.argv[3:]:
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
            if SET == 'v33' and LANG == 'hi' and kind == 'vertical' and id_ not in CARDS:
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
            add(os.path.join(sfx, {'premium': 'coins.wav'}.get(id_, 'celebrate.wav' if id_ in CARDS else 'swoosh.wav')), t, .5, hits)
            if vo(id_):
                add(vo(id_), t + .2, 1.6, voices)
            t += dur[id_]
        fmt = 'aformat=sample_rates=48000:channel_layouts=stereo'
        chain.append(f'[1:a]{fmt},atrim=0:{total},volume=0.62,afade=t=out:st={total - 1.5}:d=1.5[mu]')
        base = '[mu]'
        if voices:
            chain.append(''.join(voices) + f'amix=inputs={len(voices)}:normalize=0,apad,atrim=0:{total},asplit[vo][key]')
            chain.append('[mu][key]sidechaincompress=threshold=0.03:ratio=5:attack=30:release=220[duck]')
            base = '[duck][vo]'
        n = len(hits) + (2 if voices else 1)
        chain.append(base + ''.join(hits) + f'amix=inputs={n}:normalize=0:duration=longest,atrim=0:{total},loudnorm=I=-14:TP=-1.5:LRA=9,aresample=48000[out]')
        name = dict(v33='3.3.0', ad34='3.4.0_Ad')[SET]
        final = os.path.join(OUT, f"MasterG_{name}_{dict(hi='Hindi', en='English')[LANG]}_{kind}.mp4")
        run('ffmpeg', '-y', '-i', silent, '-i', music, *args, '-filter_complex', ';'.join(chain),
            '-map', '0:v', '-map', '[out]', '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', '-t', f'{total}', final)
        print(final, seconds(final), 's', os.path.getsize(final) // 1024, 'KB')


if __name__ == '__main__':
    {'plan': plan, 'video': video}[sys.argv[1]]()
