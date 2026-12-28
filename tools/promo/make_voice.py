"""Voice lines of the promo videos with Kokoro (Apache 2.0), offline on this PC.

  puzzle_hub/build/tts/env/Scripts/python tools/promo/make_voice.py hi [voice] [speed]

Needs sherpa-onnx and the model kokoro-multi-lang-v1_0 in puzzle_hub/build/tts.
Writes vo_<scene>.wav for make_promo.py.
"""
import ast
import os
import re
import subprocess
import sys
import unicodedata
import wave

import sherpa_onnx

HERE = os.path.dirname(os.path.abspath(__file__))
BUILD = os.path.abspath(os.path.join(HERE, '..', '..', 'puzzle_hub', 'build'))
MODEL = os.path.join(BUILD, 'tts', 'model', 'kokoro-multi-lang-v1_0')
VOICES = dict(af_bella=2, af_heart=3, am_fenrir=14, am_puck=18, hf_alpha=31, hf_beta=32, hm_omega=33, hm_psi=34)
# How every word of the lines is said (IPA, as the model was trained on it).
SAY = dict(
    hi="""
रुको ɾˈʊkoː|स्क्रोल skɾˈoːl|मत mˈʌt|करो kˈʌɾoː|ये jˈeː|है hɛː|मास्टर mˈaːsʈəɾ|जी ɟˈiː|एक ˈeːk|ऐप ˈɛːp|सत्ताईस sətˈaːiːs|गेम ɡˈeːm
बोर bˈoːɾ|हो hoː|रहे ɾəhˈeː|अकेले əkˈeːleː|खेलो kʰˈeːloː|या jaː|पूरी pˈuːɾiː|गैंग ɡˈɛːŋɡ|को koː|बुला bˈʊlaː|लो loː
राजा ɾˈaːɟaː|मंत्री mˈʌntɾiː|चोर cˈoːɾ|सिपाही sɪpˈaːhiː|अब ˈʌb|फ़ोन fˈoːn|पर pəɾ|चेहरा cˈeːhɾaː|पढ़ो pˈʌɽʰoː|पकड़ो pˈʌkɽoː|सीधा sˈiːdʰaː|बचपन bˈʌcpən|अनलॉक ˈʌnlɔːk
चार cˈaːɾ|गोटी ɡˈoːʈiː|लाइन lˈaːɪn|में mẽː|और ˈɔːɾ|सामने sˈaːmneː|वाला ʋˈaːlaː|आउट ˈaːʊʈ|सॉलिटेयर sˈɔːlɪʈˌeːəɾ|फुल fˈʊl|चिल cˈɪl|मोड mˈoːɖ
नंबर nˈʌmbəɾ|छिपी cʰˈɪpiː|तस्वीर təsʋˈiːɾ|निकालो nɪkˈaːloː|बड़े bˈʌɽeː|दिमाग़ dɪmˈaːɡ|वाली ʋˈaːliː|बात bˈaːt
पाइप pˈaːɪp|घुमाओ ɡʰʊmˈaːoː|पानी pˈaːniː|पहुँचाओ pəhʊ̃cˈaːoː|कसम kˈʌsəm|से seː|सुकून sʊkˈuːn
बिज़नेस bˈɪznəs|जैकपॉट ɟˈɛːkpɔːʈ|सौदे sˈɔːdeː|ताज़ा tˈaːzaː|ख़बरें kʰˈʌbɾẽː|बॉस bˈɔːs|फ़ील fˈiːl
ब्लॉक blˈɔːk|पज़ल pˈʌzəl|वाइल्ड ʋˈaːɪlɖ|कार्ड kˈaːɾɖ|फँस pʰˈʌ̃s|गए ɡˈʌeː|अपना ˈʌpnaː|खुद kʰˈʊd|बनाओ bənˈaːoː
पाँच pˈãːc|छोटे cʰˈoːʈeː|टेस्ट ʈˈeːsʈ|दो dˈoː|देखो dˈeːkʰoː|की kiː|उम्र ˈʊmɾ|कितनी kˈɪtniː|निकली nˈɪkliː
प्ले plˈeː|स्टोर sʈˈoːɾ|अभी əbʰˈiː|डाउनलोड ɖˈaːʊnloːɖ|चलो cˈʌloː|दिखाओ dɪkʰˈaːoː
लूडो lˈuːɖoː|ही hiː|काटो kˈaːʈoː|दोस्तों dˈoːstõː|हराओ həɾˈaːoː|ऑनलाइन ˈɔːnlaːɪn|भी bʰiː|शहर ʃˈʌhəɾ|ख़रीदो kʰəɾˈiːdoː
इंटरनेट ˈɪnʈəɾneːʈ|नहीं nəhˈĩː|कोई kˈoːiː|कोड kˈoːɖ|बताओ bətˈaːoː|पास pˈaːs|बैठे bˈɛːʈʰeː|के keː|साथ sˈaːtʰ|मुफ़्त mˈʊft
ऐड्स ˈɛːɖs|छुट्टी cʰˈʊʈʈiː|सिर्फ़ sˈɪɾf|नौ nˈɔː|रुपये ɾʊpˈəjeː|पूरा pˈuːɾaː|महीना məhˈiːnaː|चाय cˈaːj|सस्ता sˈʌstaː""",
    en='raja ɹˈɑʤə|mantri mˈʌntɹi|chor ʧˈɔɹ|sipahi sɪpˈɑhi|solitaire sˈɑlətˌɛɹ|ludo lˈudoʊ|tokens tˈoʊkənz|cities sˈɪtiz|rupees ɹupˈiz')
DEFAULT = dict(hi=('hf_alpha', 1.2), en=('af_heart', 1.12))


def lines(lang):
    """(scene, voice line) from SCENES in make_promo.py, without importing it."""
    tree = ast.parse(open(os.path.join(HERE, 'make_promo.py'), encoding='utf-8').read())
    name = 'AD_SCENES' if os.environ.get('PROMO_SET') == 'ad34' else 'SCENES'
    call = next(n.value.value for n in tree.body if isinstance(n, ast.Assign) and isinstance(n.targets[0], ast.Name) and n.targets[0].id == name)
    return [(s[0], s[1]) for s in ast.literal_eval(next(k.value for k in call.keywords if k.arg == lang))]


def lexicon(lang, texts):
    """Writes the word list for the engine; every word must be in it."""
    own = {}
    for e in re.split(r'[|\n]', SAY[lang].strip()):
        w, ph = e.split(' ')
        own[unicodedata.normalize('NFC', w)] = ' '.join(unicodedata.normalize('NFD', ph).replace('c\u0327', 'ç'))
    if lang == 'en':
        for row in open(os.path.join(MODEL, 'lexicon-us-en.txt'), encoding='utf-8'):
            w, ph = row.rstrip('\n').split(' ', 1)
            own.setdefault(w, ph)
    missing = {w for t in texts for w in re.split(r"[\s,.!?]+", t.lower()) if w and w not in own}
    if missing:
        raise SystemExit(f'no pronunciation for {missing}')
    path = os.path.join(BUILD, 'tts', f'lexicon-{lang}.txt')
    open(path, 'w', encoding='utf-8', newline='\n').write(''.join(f'{w} {ph}\n' for w, ph in own.items()))
    return path


def main():
    lang = sys.argv[1]
    voice = sys.argv[2] if len(sys.argv) > 2 else DEFAULT[lang][0]
    speed = float(sys.argv[3]) if len(sys.argv) > 3 else DEFAULT[lang][1]
    ad = os.environ.get('PROMO_SET', 'v33')
    out = sys.argv[4] if len(sys.argv) > 4 else os.path.join(BUILD, 'promo', lang if ad == 'v33' else f'{ad}_{lang}')
    os.makedirs(out, exist_ok=True)

    def f(n):
        return os.path.join(MODEL, n)

    script = [(i, unicodedata.normalize('NFC', t).replace('।', '.')) for i, t in lines(lang)]
    tts = sherpa_onnx.OfflineTts(sherpa_onnx.OfflineTtsConfig(
        model=sherpa_onnx.OfflineTtsModelConfig(
            kokoro=sherpa_onnx.OfflineTtsKokoroModelConfig(
                model=f('model.onnx'), voices=f('voices.bin'), tokens=f('tokens.txt'), data_dir=f('espeak-ng-data'),
                lexicon=lexicon(lang, [t for _, t in script]), lang=lang),
            num_threads=4),
        max_num_sentences=1))
    total = 0.0
    for scene, text in script:
        a = tts.generate(text, sid=VOICES[voice], speed=speed)
        raw = os.path.join(out, f'raw_{scene}.wav')
        with wave.open(raw, 'wb') as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(a.sample_rate)
            w.writeframes(b''.join(int(max(-1, min(1, s)) * 32767).to_bytes(2, 'little', signed=True) for s in a.samples))
        # Cut silence, shorten long pauses, clear and even speech.
        p = os.path.join(out, f'vo_{scene}.wav')
        subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', raw, '-af',
                        'silenceremove=start_periods=1:start_threshold=-45dB:stop_periods=-1:stop_duration=0.2:stop_threshold=-45dB:stop_silence=0.14,'
                        'highpass=f=85,equalizer=f=3200:t=q:w=1:g=3,acompressor=threshold=0.12:ratio=3:attack=8:release=90:makeup=2,'
                        'loudnorm=I=-16:TP=-2,aresample=48000', '-ac', '1', p], check=True)
        os.remove(raw)
        with wave.open(p) as w:
            d = w.getnframes() / w.getframerate()
        total += d
        print(f'{scene:6} {d:5.2f}s  {text}', flush=True)
    print(f'{lang} {voice} total {total:.1f}s')


if __name__ == '__main__':
    main()
