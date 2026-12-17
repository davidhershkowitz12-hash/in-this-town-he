# Hebrew: story, voice, word times, captions

The rest of this skill was measured on English shorts. This file holds everything that changes when the voice and the on-screen
text are Hebrew. It wins over the English defaults wherever they disagree (words per second, text-to-speech, caption drawing, fonts).

## 1. Story and script in Hebrew
- The hook line: "בעיר הזו, ..." said as if normal ("בעיר הזו, כולם לובשים לבן. חוץ ממני."). Variants keep the same shape:
  "בבית הספר הזה, ...", "בעולם הזה, ...". The rule sits in the first sentence, the hero's exception in the first two.
- Hebrew has grammatical gender: pick the hero's gender with the user once, then keep every verb, adjective and "ממני/ממנה" consistent.
  A mismatch is the most common mistake a Hebrew viewer notices at once.
- Spoken register, short sentences, present tense for the town's rules ("כאן כולם ישנים ביום"), past tense for what happened to the hero.
- Numbers as words in the gender of the counted noun ("שלוש שעות", "שלושה ימים"); digits make the voice and the captions disagree.
- English names and brands: write them in Hebrew letters in `script.txt` ("רובלוקס", "טיקטוק") so the voice, the word times and the
  captions all use one spelling.
- Words that a text-to-speech voice can read two ways (ספר/סַפָּר, בוקר/בּוֹקֵר) get niqqud **only in the copy sent to the voice**
  (`script_tts.txt`); captions use `script.txt` without niqqud.
- Pace: a Hebrew word carries its prefixes (ו, ה, ב, ש, ל, מ), so the same speech has fewer words than in English. The English
  3.5-4.7 words/s target does not transfer. Estimate length at about 3 words/s before recording, then measure the first real voice
  and use that measured rate (write it in `TOOLS.md`). The "no pause over 0.8 s" and lively-delivery rules still hold.

## 2. Voice
Kokoro (the English default) has no Hebrew voice. Offer, in this order, and let the user choose once:
1. **The user's own recording** (recommended: the most natural Hebrew, and their channel's voice). One take, quiet room, phone is fine.
2. **ElevenLabs** (paid credits; the user may have its connector). Model `eleven_v3` speaks Hebrew. Pick a voice from
   `creative_list_voices`, generate one sentence as a sample, get a yes before generating the whole script.
3. **edge-tts** (free, needs internet, no key): `pip install edge-tts`, then
   `python -m edge_tts --voice he-IL-HilaNeural --file script_tts.txt --write-media voice.mp3` (male: `he-IL-AvriNeural`; `--rate=+10%` for a livelier
   storyteller). It is an unofficial use of Microsoft's online read-aloud service: fine for drafts; tell the user, and prefer 1 or 2 for
   videos they monetise.
Whatever the source: convert to `voice.wav` (48 kHz mono) with ffmpeg, then make word times from that exact file.

## 3. Word times
- Model: `ivrit-ai/whisper-large-v3-turbo-ct2` with `faster-whisper` (`word_timestamps=True`, `language="he"`). It is far more accurate on
  Hebrew than the stock Whisper models. ~1.7 GB on first use; reuse an existing copy if the user already has one.
- Keep the cache path free of Hebrew characters (`HF_HOME=C:\hf-cache` or similar): Hebrew Windows user names break model loading.
- Decode with ffmpeg and pass the samples as an array (faster-whisper's own decoder breaks with some PyAV versions).
- Align recognised words to `script.txt` with a sequence matcher, the same as `pipeline.md` 7: timing from the recognition, spelling from
  the script. Normalise before matching: strip niqqud (U+0591-U+05C7), geresh/gershayim, maqaf and punctuation.
- Whisper splits "ה-AI" into "ה" + "-AI": glue a token that starts with `-` or `־` back onto the word before it.
- Word start times come about 0.1 s early; captions look right when each word is shown from its start, but anchor sharp events
  (a vanish, a flash) to `start + 0.1`.

## 4. Captions (right to left)
Pillow draws Hebrew backwards unless it has libraqm (check: `from PIL import features; features.check("raqm")`; usually False on Windows).
Do not reverse strings to fix it: punctuation, numbers and English words then land on the wrong side. Burn the captions with ffmpeg's
libass instead, which shapes Hebrew correctly. Keep Pillow for stickers and non-text graphics.

Write an `.ass` file from `words.json` and burn it in the assembly step, after cropping and scaling to 1080 x 1920:

```python
def ass_time(t):  # ASS wants h:mm:ss.cc
    cs = round(t * 100); return f"{cs // 360000}:{cs // 6000 % 60:02}:{cs // 100 % 60:02}.{cs % 100:02}"

def write_ass(words, path, font="Arial", size=86, y_margin=560, hl="&H0000D7FF&", max_words=3):
    # words: [{"w","s","e"}] in spoken order; chunks of <= max_words, broken after punctuation
    chunks, cur = [], []
    for w in words:
        cur.append(w)
        if len(cur) == max_words or w["w"][-1] in ".,!?:;":
            chunks.append(cur); cur = []
    if cur: chunks.append(cur)
    head = ("[Script Info]\nScriptType: v4.00+\nPlayResX: 1080\nPlayResY: 1920\nWrapStyle: 0\n\n[V4+ Styles]\n"
            "Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, "
            "StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding\n"
            f"Style: Cap,{font},{size},&H00FFFFFF,&H00FFFFFF,&H00000000,&H64000000,-1,0,0,0,100,100,0,0,1,7,2,2,60,60,{y_margin},-1\n\n"
            "[Events]\nFormat: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\n")
    lines = []
    for ci, ch in enumerate(chunks):
        end_of_chunk = chunks[ci + 1][0]["s"] if ci + 1 < len(chunks) else ch[-1]["e"] + 0.4
        for i, w in enumerate(ch):  # one event per spoken word: same chunk, the spoken word highlighted
            t0, t1 = w["s"], (ch[i + 1]["s"] if i + 1 < len(ch) else end_of_chunk)
            text = " ".join(("{\\c" + hl + "}" + x["w"] + "{\\c&H00FFFFFF&}") if j == i else x["w"] for j, x in enumerate(ch))
            lines.append(f"Dialogue: 0,{ass_time(t0)},{ass_time(t1)},Cap,,0,0,0,,{text}")
    assert sum(len(c) for c in chunks) == len(words)  # every spoken word exactly once
    open(path, "w", encoding="utf-8-sig").write(head + "\n".join(lines) + "\n")
```
Burn: `ffmpeg -i video.mp4 -vf "ass=captions.ass:shaping=complex:fontsdir=fonts" -c:a copy out.mp4`.
- `Encoding` must be `-1` (the value 177 misplaces parentheses) and the filter is `ass=...:shaping=complex`, not `subtitles=`.
- Highlight by colour per word as above. A `\k`/`\kf` karaoke sweep fills left to right, which is backwards in Hebrew.
- On Windows, run ffmpeg from the folder that holds `captions.ass` and pass a relative path: a `C:` drive colon breaks the filter argument.
- Text stays in logical order exactly as spoken; an English word inside a Hebrew line is placed correctly by libass on its own.
- Fonts: Arial Bold (on every Windows machine) works with no setup. For a bolder caption look, put Heebo or Rubik (free, OFL, Google
  Fonts) as static `.ttf` files in the project's `fonts` folder and set `font="Heebo"`; size, colour and position stay the user's style
  choice (`styles.md`).
- Signs, phone screens and stickers inside the Roblox scene: a Roblox `TextLabel` renders Hebrew right to left on its own; check one
  in a still before relying on it.

## 5. Checks before showing the user
- Every caption word equals the script word (no niqqud, no recognition spelling), count equal to `words.json`.
- One still of a caption with an English word or a number inside it, to confirm the order on screen.
- The measured words per second and longest pause from the finished voice, reported in the quality report.
