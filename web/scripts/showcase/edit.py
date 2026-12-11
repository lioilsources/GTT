#!/usr/bin/env python3
"""Showcase video editor (web/scripts/showcase/README.md).

Cuts the clips recorded by web/scripts/showcase.ts into the final videos: one TikTok per city
(9:16), the YouTube montage (16:9) and the minigame strobe (both formats). Mixes music, the game's
own radio (offline render + voiced joke clips with Czech subtitles), tyre squeal on the frames
where the game drew skid marks, and normalises loudness to -14 LUFS. Needs ffmpeg, numpy, Pillow.

  python3 edit.py --repo <repo> --work <work dir> --out <output dir> [--only tiktok,yt,strobe]

<work>/city/*.mp4|json   city clips (gen_shots.py ids: <city>_<kind>_<p|l>)
<work>/mg/mg_<id>.mp4    minigame clips
<work>/music/*.wav       music beds (<city>_N, montage_N, strobe_N) and squeal_* effects
<work>/radio/NN_<id>.wav radio stations rendered by web/scripts/radioRender.ts
"""
import argparse
import json
import math
import os
import random
import re
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SR = 48000
FPS = 30
CITIES = ['nyc', 'prague', 'tokyo', 'moscow', 'istanbul', 'rio', 'hongkong']
FONT = '/System/Library/Fonts/Avenir Next.ttc'  # macOS; Bold 0, Demi 2, Medium 5, Heavy 8 (--font to change)
ACCENT = (0xF4, 0xC4, 0x30)
DARK = (0x1C, 0x1C, 0x22)

# Radio joke per city: (lang, intro id, joke id); Hong Kong has no voiced clips (specs/radiotalk.md).
JOKES = {
    'prague': ('cs', 'i1', 'j07'),
    'nyc': ('en', 'i3', 'j08'),
    'tokyo': ('ja', 'i1', 'j01'),
    'moscow': ('ru', 'i1', 'j08'),
    'istanbul': ('tr', 'i1', 'j05'),
    'rio': ('pt', 'i1', 'j10'),
}
# Station the HUD radio button tunes first (radio.stations order) and its offline render.
STATION_WAV = '01_minimal.wav'

A = None  # parsed args


def run(cmd, **kw):
    r = subprocess.run(cmd, capture_output=True, text=True, **kw)
    if r.returncode != 0:
        sys.stderr.write(' '.join(cmd)[:2000] + '\n' + r.stderr[-3000:])
        raise SystemExit(f'command failed: {cmd[0]}')
    return r


def font(size, idx=0):
    return ImageFont.truetype(A.font, size, index=idx if A.font.endswith('.ttc') else 0)


# ---------------------------------------------------------------- text
def i18n():
    return json.load(open(os.path.join(A.repo, 'i18n', 'cs.json')))


def city_names():
    names = {}
    for c in CITIES:
        for line in open(os.path.join(A.repo, 'content', 'cities', c, 'city.yaml')):
            m = re.match(r'^name:\s*(.+)$', line)
            if m:
                names[c] = m.group(1).strip()
                break
    return names


def joke_texts(city, lang, intro, joke):
    """(intro, joke) Czech text: the line itself for cs, else its `# cs:` comment (one file per city)."""
    lines = open(os.path.join(A.repo, 'content', 'radio', f'jokes.{city}.yaml')).read().splitlines()
    out = []
    for want in (intro, joke):
        for i, l in enumerate(lines):
            m = re.search(r'\{id: ' + want + r',.*text: "(.*)"\}', l)
            if not m:
                continue
            if lang == 'cs':
                out.append(m.group(1))
            else:
                c = lines[i + 1].strip()
                t = c.split('cs:', 1)[1].strip()
                t = re.sub(r'\s+–\s+(slovní hříčka|nejznámější.*|Čapajev.*)$', '', t)
                out.append(t)
            break
    return out


def wrap(draw, text, f, maxw):
    words, lines, cur = text.split(), [], ''
    for w in words:
        t = (cur + ' ' + w).strip()
        if draw.textlength(t, font=f) <= maxw:
            cur = t
        else:
            if cur:
                lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


def png_title(path, w, h, big, small, band=True, y=0.5):
    """City / game title: accent name over a dark band, small line above."""
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = min(w, h)
    fb, fs = font(int(s * 0.11), 8), font(int(s * 0.04), 2)
    lines = wrap(d, big, fb, w * 0.86)
    lh = int(s * 0.12)
    block = lh * len(lines) + int(s * 0.07)
    top = int(h * y - block / 2)
    if band:
        pad = int(s * 0.04)
        band_im = Image.new('RGBA', (w, block + 2 * pad), DARK + (200,))
        im.alpha_composite(band_im, (0, top - pad))
    d.text((w / 2, top), small.upper(), font=fs, fill=(255, 255, 255, 230), anchor='mt')
    yy = top + int(s * 0.07)
    for ln in lines:
        # soft shadow
        sh = Image.new('RGBA', (w, h), (0, 0, 0, 0))
        ImageDraw.Draw(sh).text((w / 2 + 3, yy + 4), ln, font=fb, fill=(0, 0, 0, 160), anchor='mt')
        im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(4)))
        d.text((w / 2, yy), ln, font=fb, fill=ACCENT + (255,), anchor='mt')
        yy += lh
    im.save(path)


def png_card(path, w, h, lines, sub=None, alpha=215):
    """Full-frame intro/outro card: dark veil, big accent title, white lines."""
    im = Image.new('RGBA', (w, h), DARK + (alpha,))
    d = ImageDraw.Draw(im)
    s = min(w, h)
    fb, fm = font(int(s * 0.16), 8), font(int(s * 0.045), 2)
    d.text((w / 2, h * 0.42), lines[0], font=fb, fill=ACCENT + (255,), anchor='mm')
    yy = h * 0.42 + s * 0.13
    for ln in lines[1:]:
        for wl in wrap(d, ln, fm, w * 0.86):
            d.text((w / 2, yy), wl, font=fm, fill=(255, 255, 255, 235), anchor='mm')
            yy += s * 0.065
    if sub:
        d.text((w / 2, h * 0.9), sub, font=font(int(s * 0.03), 5), fill=(255, 255, 255, 170), anchor='mm')
    im.save(path)


def png_subtitle(path, w, h, text, y=0.66, tag=None):
    """Burned-in subtitle: white text on the game's dark pill, optional small tag above."""
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = min(w, h)
    f = font(int(s * 0.048), 2)
    lines = wrap(d, text, f, w * 0.82)
    lh = int(s * 0.062)
    bw = max(d.textlength(l, font=f) for l in lines) + s * 0.06
    bh = lh * len(lines) + s * 0.04
    x0, y0 = (w - bw) / 2, h * y - bh / 2
    d.rounded_rectangle([x0, y0, x0 + bw, y0 + bh], radius=int(s * 0.03), fill=(0x15, 0x15, 0x1B, 215))
    if tag:
        ft = font(int(s * 0.032), 0)
        tw = d.textlength(tag, font=ft) + s * 0.04
        d.rounded_rectangle([w / 2 - tw / 2, y0 - s * 0.055, w / 2 + tw / 2, y0 - s * 0.008], radius=int(s * 0.02), fill=ACCENT + (240,))
        d.text((w / 2, y0 - s * 0.031), tag, font=ft, fill=DARK + (255,), anchor='mm')
    yy = y0 + s * 0.02
    for l in lines:
        d.text((w / 2, yy), l, font=f, fill=(255, 255, 255, 255), anchor='mt')
        yy += lh
    im.save(path)


def png_label(path, w, h, text, y=0.9):
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = min(w, h)
    f = font(int(s * 0.05), 0)
    tw = d.textlength(text, font=f) + s * 0.07
    d.rounded_rectangle([w / 2 - tw / 2, h * y - s * 0.045, w / 2 + tw / 2, h * y + s * 0.045], radius=int(s * 0.045), fill=DARK + (225,))
    d.text((w / 2, h * y), text, font=f, fill=ACCENT + (255,), anchor='mm')
    im.save(path)


# ---------------------------------------------------------------- audio
def load(path, mono=False):
    r = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-f', 'f32le', '-ac', '1' if mono else '2', '-ar', str(SR), '-'],
                       capture_output=True, check=True)
    a = np.frombuffer(r.stdout, dtype=np.float32)
    return a.copy() if mono else a.reshape(-1, 2).copy()


def save_wav(path, a):
    p = subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ac', '2', '-ar', str(SR), '-i', '-', '-c:a', 'pcm_s24le', path],
                         stdin=subprocess.PIPE)
    p.communicate(np.ascontiguousarray(a, dtype=np.float32).tobytes())


def mix_in(dst, src, at, gain=1.0):
    i = int(round(at * SR))
    if i >= len(dst):
        return
    if src.ndim == 1:
        src = np.stack([src, src], 1)
    n = min(len(src), len(dst) - i)
    if i < 0:
        src, n = src[-i:], min(len(src) + i, len(dst))
        i = 0
    dst[i:i + n] += src[:n] * gain


def env_ramp(n_total, points):
    """Piecewise-linear gain envelope over n_total samples; points = [(t, g), …] sorted."""
    t = np.arange(n_total) / SR
    xs, ys = zip(*points)
    return np.interp(t, xs, ys).astype(np.float32)


def fade(a, fin, fout):
    a = a.copy()
    ni, no = int(fin * SR), int(fout * SR)
    if ni:
        a[:ni] *= np.linspace(0, 1, ni)[:, None] if a.ndim == 2 else np.linspace(0, 1, ni)
    if no:
        a[-no:] *= np.linspace(1, 0, no)[:, None] if a.ndim == 2 else np.linspace(1, 0, no)
    return a


def beat_grid(a, bpm):
    """Beat period and phase of a music bed: spectral-flux onsets folded on the bpm grid (±3 %)."""
    m = a.mean(1) if a.ndim == 2 else a
    hop, win = 512, 1024
    n = (len(m) - win) // hop
    frames = np.lib.stride_tricks.as_strided(m, (n, win), (m.strides[0] * hop, m.strides[0]))
    spec = np.abs(np.fft.rfft(frames * np.hanning(win), axis=1))
    flux = np.maximum(0, np.diff(np.log1p(spec), axis=0)).sum(1)
    flux = flux - np.convolve(flux, np.ones(16) / 16, 'same')
    flux = np.maximum(flux, 0)
    ft = (np.arange(len(flux)) + 1) * hop / SR
    best = (-1, 60 / bpm, 0)
    for b in np.linspace(bpm * 0.97, bpm * 1.03, 25):
        per = 60 / b
        for ph in np.linspace(0, per, 48, endpoint=False):
            idx = np.round((np.arange(ph, ft[-1], per)) * SR / hop).astype(int) - 1
            idx = idx[(idx >= 0) & (idx < len(flux))]
            sc = flux[idx].mean()
            if sc > best[0]:
                best = (sc, per, ph)
    return best[1], best[2]


# Variants where a Whisper check heard something like vocal chops: not used.
SKIP_BEDS = {'moscow_0.wav', 'tokyo_0.wav', 'strobe_1.wav'}


def pick_bed(prefix):
    """The variant whose first 10 s are loudest (no long quiet intro)."""
    best = None
    for f in sorted(os.listdir(os.path.join(A.work, 'music'))):
        if re.match(prefix + r'_\d+\.wav$', f) and f not in SKIP_BEDS:
            a = load(os.path.join(A.work, 'music', f))
            e = float(np.sqrt((a[:SR * 10] ** 2).mean()))
            if not best or e > best[0]:
                best = (e, f, a)
    return best[1], best[2]


SQUEALS = None


def synth_squeal(L, rnd):
    """Procedural tyre squeal: a wobbling ~1.2–1.6 kHz tone with harmonics, rough amplitude, hiss."""
    n = int(L * SR)
    t = np.arange(n) / SR
    base = rnd.uniform(1150, 1500)
    walk = np.cumsum(np.random.default_rng(rnd.randint(0, 1 << 30)).normal(0, 1, n)) / np.sqrt(SR) * 60
    f = base + 90 * np.sin(2 * np.pi * rnd.uniform(4, 7) * t) + walk
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = np.sin(ph) + 0.45 * np.sin(2 * ph + 0.3) + 0.18 * np.sin(3 * ph + 1.1)
    g = np.random.default_rng(rnd.randint(0, 1 << 30))
    rough = np.convolve(g.normal(0, 1, n), np.ones(240) / 240, 'same')
    amp = np.clip(0.75 + 2.5 * rough, 0.25, 1.2)
    hiss = g.normal(0, 1, n)
    hiss = hiss - np.convolve(hiss, np.ones(12) / 12, 'same')  # crude high-pass
    out = (tone * amp * 0.28 + hiss * 0.05).astype(np.float32)
    return out


def squeal_track(total_s, runs):
    """Tyre squeal on skid runs [(t0, t1, speed)]: synthesized squeal over the SPARK tyre-noise SFX."""
    global SQUEALS
    if SQUEALS is None:
        d = os.path.join(A.work, 'music')
        SQUEALS = {k: [load(os.path.join(d, f), mono=True) for f in sorted(os.listdir(d)) if f.startswith(k) and f.endswith('.wav')]
                   for k in ('squeal_long', 'squeal_short')}
    out = np.zeros((int(total_s * SR) + SR, 2), np.float32)
    rnd = random.Random(5)
    for t0, t1, v in runs:
        L = min(max(t1 - t0 + 0.25, 0.35), 3.0)
        seg = synth_squeal(L, rnd)
        noise = SQUEALS['squeal_long'] or SQUEALS['squeal_short']
        if noise:
            src = rnd.choice(noise)
            k = min(len(seg), len(src))
            off = rnd.randint(0, max(0, len(src) - k - 1))
            seg[:k] += src[off:off + k] * 0.8
        seg = fade(seg, 0.04, min(0.3, L / 3))
        g = 0.55 + 0.45 * min(1.0, v / 20)
        mix_in(out, seg, t0, g)
    return out


def loudnorm(src, dst):
    """Two-pass EBU R128 to -14 LUFS, true peak -2.5 dBTP."""
    r = run(['ffmpeg', '-hide_banner', '-i', src, '-af', 'loudnorm=I=-14:TP=-2.5:LRA=11:print_format=json', '-f', 'null', '-'])
    js = json.loads(r.stderr[r.stderr.rfind('{'):r.stderr.rfind('}') + 1])
    af = ('loudnorm=I=-14:TP=-2.5:LRA=11:linear=true:measured_I={input_i}:measured_TP={input_tp}:measured_LRA={input_lra}:'
          'measured_thresh={input_thresh}:offset={target_offset}').format(**js)
    run(['ffmpeg', '-v', 'error', '-y', '-i', src, '-af', af, '-ar', str(SR), '-c:a', 'pcm_s24le', dst])


# ---------------------------------------------------------------- video
_DUR = {}


def clip_len(src):
    if src not in _DUR:
        _DUR[src] = float(run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', src]).stdout)
    return _DUR[src]


def fit(src, tin, dur):
    """Start time moved back so `dur` seconds fit before the clip ends (the cut keeps its length)."""
    return max(0.0, min(tin, clip_len(src) - dur - 1.5 / FPS))


class Timeline:
    """Segments rendered one by one to intermediates, then concatenated; overlays and flashes at global times."""

    def __init__(self, name, w, h):
        self.name, self.w, self.h = name, w, h
        self.dir = os.path.join(A.work, 'build', name)
        os.makedirs(self.dir, exist_ok=True)
        self.segs, self.frames = [], 0
        self.overlays, self.flashes, self.skids = [], [], []

    @property
    def t(self):
        return self.frames / FPS

    def add(self, src, tin, dur, vf=None, clip_log=None, png=None):
        n = max(1, int(round(dur * FPS)))
        tin = fit(src, tin, n / FPS)
        out = os.path.join(self.dir, f'{len(self.segs):03d}.mp4')
        filt = vf or f'scale={self.w}:{self.h}:flags=lanczos'
        if png:
            run(['ffmpeg', '-v', 'error', '-y', '-ss', f'{tin:.4f}', '-i', src, '-i', png, '-frames:v', str(n), '-filter_complex',
                 f'[0:v]{filt},fps={FPS}[b];[b][1:v]overlay=0:0,format=yuv420p[o]', '-map', '[o]',
                 '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '12', '-an', out])
        else:
            run(['ffmpeg', '-v', 'error', '-y', '-ss', f'{tin:.4f}', '-i', src, '-frames:v', str(n), '-vf', f'{filt},fps={FPS},format=yuv420p',
                 '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '12', '-an', out])
        if clip_log:
            self._skids(clip_log, tin, n / FPS)
        self.segs.append(out)
        start = self.t
        self.frames += n
        return start

    def add_multi(self, srcs, dur, filter_complex, png=None):
        """A segment built from several inputs [(src, tin)] with a filter graph ending in [v]."""
        n = max(1, int(round(dur * FPS)))
        out = os.path.join(self.dir, f'{len(self.segs):03d}.mp4')
        cmd = ['ffmpeg', '-v', 'error', '-y']
        for src, tin in srcs:
            cmd += ['-ss', f'{fit(src, tin, n / FPS):.4f}', '-i', src]
        tail = f';[v]fps={FPS},format=yuv420p[o]'
        if png:
            cmd += ['-i', png]
            tail = f';[v]fps={FPS}[b];[b][{len(srcs)}:v]overlay=0:0,format=yuv420p[o]'
        cmd += ['-filter_complex', filter_complex + tail, '-map', '[o]', '-frames:v', str(n),
                '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '12', '-an', out]
        run(cmd)
        self.segs.append(out)
        start = self.t
        self.frames += n
        return start

    def _skids(self, log, tin, dur):
        fr = [f for f in log['frames'] if tin <= f['t'] < tin + dur]
        run0, last, vmax = None, None, 0
        for f in fr:
            if f['skid']:
                if run0 is None or f['t'] - last > 0.25:
                    if run0 is not None:
                        self.skids.append((self.t + run0 - tin, self.t + last - tin + 1 / FPS, vmax))
                    run0, vmax = f['t'], 0
                last = f['t']
                vmax = max(vmax, f['v'])
        if run0 is not None:
            self.skids.append((self.t + run0 - tin, self.t + last - tin + 1 / FPS, vmax))

    def overlay(self, png, t0, t1, fade_s=0.25):
        self.overlays.append((png, t0, t1, fade_s))

    def flash(self, t):
        self.flashes.append(t)

    def render(self, audio_wav, out_mp4):
        lst = os.path.join(self.dir, 'list.txt')
        with open(lst, 'w') as f:
            for s in self.segs:
                f.write(f"file '{s}'\n")
        cat = os.path.join(self.dir, 'cat.mp4')
        run(['ffmpeg', '-v', 'error', '-y', '-f', 'concat', '-safe', '0', '-i', lst, '-c', 'copy', cat])
        cmd = ['ffmpeg', '-v', 'error', '-y', '-i', cat, '-i', audio_wav]
        fc, last = [], '0:v'
        total = self.t
        for k, (png, t0, t1, fs) in enumerate(self.overlays):
            # The still runs the whole video from t = 0 (same clock as the cut), faded in and out at absolute times.
            fs = max(fs, 1 / FPS)
            cmd += ['-loop', '1', '-framerate', str(FPS), '-t', f'{total:.3f}', '-i', png]
            fc.append(f'[{k + 2}:v]format=rgba,fade=t=in:st={t0:.3f}:d={fs:.3f}:alpha=1,fade=t=out:st={max(t0, t1 - fs):.3f}:d={fs:.3f}:alpha=1[o{k}]')
            fc.append(f'[{last}][o{k}]overlay=0:0:eof_action=pass:enable=\'between(t,{t0:.3f},{t1:.3f})\'[v{k}]')
            last = f'v{k}'
        # Photosensitivity-safe flashes: white (not red), at most 60 % for one frame, 30 % the next.
        for k, t in enumerate(self.flashes):
            fc.append(f"[{last}]drawbox=x=0:y=0:w=iw:h=ih:color=white@0.55:t=fill:enable='between(t,{t:.3f},{t + 0.999 / FPS:.3f})',"
                      f"drawbox=x=0:y=0:w=iw:h=ih:color=white@0.25:t=fill:enable='between(t,{t + 1 / FPS:.3f},{t + 1.999 / FPS:.3f})'[f{k}]")
            last = f'f{k}'
        fc.append(f'[{last}]format=yuv420p[vout]')
        cmd += ['-filter_complex', ';'.join(fc), '-map', '[vout]', '-map', '1:a', '-c:v', 'libx264', '-preset', 'slow', '-crf', '19', '-maxrate', '16M', '-bufsize', '32M',
                '-profile:v', 'high', '-pix_fmt', 'yuv420p', '-r', str(FPS), '-c:a', 'aac', '-b:a', '192k', '-ar', str(SR),
                '-movflags', '+faststart', '-shortest', out_mp4]
        run(cmd)


def clip(name):
    p = os.path.join(A.work, 'city', name)
    return p + '.mp4', json.load(open(p + '.json'))


def best_window(log, dur, want='skid', avoid_postcard=True):
    """Clip start time for a `dur` window: most skid frames (drift) or most speed, no postcard if possible."""
    fr = log['frames']
    n = len(fr)
    k = int(dur * FPS)
    if k >= n:
        return 0.0
    cards = [e['t'] for e in log['events'] if e['kind'] == 'postcard']
    best, bt = -1e9, 0.0
    for i in range(0, n - k, 3):
        t0, t1 = fr[i]['t'], fr[i + k - 1]['t']
        sc = sum(f['skid'] for f in fr[i:i + k]) * 3 if want == 'skid' else 0
        sc += sum(f['v'] for f in fr[i:i + k]) / k * 0.2
        if avoid_postcard and any(t0 - 2.2 <= c <= t1 for c in cards):
            sc -= 50
        if want == 'postcard' and any(t0 + 0.5 <= c <= t1 - 1.0 for c in cards):
            sc += 100
        if sc > best:
            best, bt = sc, fr[i]['t']
    return bt


def portrait_vf(w, h):
    return f'scale={w}:{h}:flags=lanczos'


# ---------------------------------------------------------------- radio
def radio_parts(city):
    """(station audio, [(clip audio, czech text, tag)]) for the radio break of a city."""
    station = load(os.path.join(A.work, 'radio', STATION_WAV))
    parts = []
    if city in JOKES:
        lang, i, j = JOKES[city]
        texts = joke_texts(city, lang, i, j)
        # Clip paths from talk.json: the clips of a city live in its own folder (specs/radiotalk.md v2).
        talk = json.load(open(os.path.join(A.repo, 'assets', 'radio', 'talk.json')))['cities'][city]
        clips = {os.path.splitext(os.path.basename(p))[0]: p for p in talk['intros'] + talk['jokes']}
        for cid, txt in zip((i, j), texts):
            parts.append((load(os.path.join(A.repo, 'assets', clips[cid])), txt))
    return station, parts


def place_radio(tl, music, t_on, until, city, sub_y, tag, tune):
    """Radio switched on at t_on: the bed fades out, the station plays to `until`, the intro and the
    joke play ducked (radio.talk: duck 0.25, fade 0.6 s, gap 0.35 s) with Czech subtitles."""
    station, parts = radio_parts(city)
    st = fade(station[: int((until - t_on + 0.5) * SR)], 0.25, 0.6)
    speech_at = t_on + 1.4
    t, segs = speech_at, []
    for k, (clipa, txt) in enumerate(parts):
        segs.append((t, t + len(clipa) / SR, clipa, txt))
        t += len(clipa) / SR + (0.35 if k == 0 else 0)
    # Station gain with ducking under the speech.
    n = len(st)
    pts = [(0, 1.0)]
    if segs:
        s0, s1 = segs[0][0] - t_on, segs[-1][1] - t_on
        pts += [(max(0.01, s0 - 0.6), 1.0), (s0, 0.25), (s1, 0.25), (s1 + 0.6, 1.0)]
    pts.append((n / SR + 1, 1.0))
    st = st * env_ramp(n, pts)[:, None]
    mix_in(music, st, t_on, tune)
    for (a, b, clipa, txt) in segs:
        mix_in(music, clipa, a, 1.15)
        # Long jokes: subtitle in chunks of whole sentences, timed by length.
        chunks = split_sub(txt)
        tot = sum(len(c) for c in chunks)
        cur = a
        for c in chunks:
            d = (b - a) * len(c) / tot
            png = os.path.join(tl.dir, f'sub_{len(tl.overlays)}.png')
            png_subtitle(png, tl.w, tl.h, c, y=sub_y, tag=tag)
            tl.overlay(png, cur, min(cur + d + 0.15, b + 0.4), 0.12)
            cur += d
    return segs[-1][1] if segs else t_on + 4


def split_sub(txt, maxc=95):
    if len(txt) <= maxc:
        return [txt]
    sents = re.findall(r'[^.!?…]+[.!?…]+[“”"«»]?\s*|[^.!?…]+$', txt)
    out, cur = [], ''
    for s in sents:
        if len(cur) + len(s) > maxc and cur:
            out.append(cur.strip())
            cur = s
        else:
            cur += s
    if cur.strip():
        out.append(cur.strip())
    return out


# ---------------------------------------------------------------- products
def tiktok(city, names, t):
    W, H = 1080, 1920
    tl = Timeline(f'tiktok_{city}', W, H)
    plan = [('lm', 6.0, 'postcard'), ('drift', 5.0, 'skid'), ('nature', 5.0, 'speed'), ('cockpit', 3.0, 'speed'), ('lm2', 4.0, 'speed')]
    has_joke = city in JOKES
    station, parts = radio_parts(city)
    talk = sum(len(p[0]) / SR for p in parts) + 0.35 * (len(parts) > 1)
    radio_len = 1.4 + talk + 1.2 if parts else 6.0
    total_target = min(40.0, sum(p[1] for p in plan) + radio_len + 2.5)
    # Squeeze the drive part when the joke is long (Rio).
    over = sum(p[1] for p in plan) + radio_len + 2.5 - 40.0
    scale = 1.0 if over <= 0 else max(0.6, 1 - over / sum(p[1] for p in plan))
    for kind, dur, want in plan:
        src, log = clip(f'{city}_{kind}_p')
        d = dur * scale
        tin = best_window(log, d, want, avoid_postcard=(want != 'postcard'))
        tl.add(src, tin, d, portrait_vf(W, H), log)
    # Radio: the radio shot from its click on, then the drive goes on with the joke.
    src, log = clip(f'{city}_radio_p')
    on_evt = next((e['t'] for e in log['events'] if e['kind'] == 'radio'), 0.4)
    tin = max(0, on_evt - 0.5)
    t_on = tl.t + 0.5
    avail = len(log['frames']) / FPS - tin
    tl.add(src, tin, min(avail, radio_len), portrait_vf(W, H), log)
    # Not enough radio footage (long jokes): the drive goes on with the rest of other shots.
    left = radio_len - avail
    for kind in ('nature', 'lm2', 'lm'):
        if left <= 0.1:
            break
        src2, log2 = clip(f'{city}_{kind}_p')
        d = min(left, clip_len(src2) - 3.0)
        tl.add(src2, 3.0, d, portrait_vf(W, H), log2)
        left -= d
    # Outro: 2.5 s card over the last moments of the first landmark shot.
    src, log = clip(f'{city}_lm2_p')
    o0 = tl.add(src, max(0, len(log['frames']) / FPS - 2.6), 2.5, f'scale={W}:{H},gblur=sigma=12', None)
    total = tl.t
    # Overlays: title at the start, end card.
    p = os.path.join(tl.dir, 'title.png')
    png_title(p, W, H, names[city], t['appTitle'], y=0.36)
    tl.overlay(p, 0.0, 2.0)
    p = os.path.join(tl.dir, 'end.png')
    png_card(p, W, H, [t['appTitle'], names[city], t['introTitle']], alpha=150)
    tl.overlay(p, o0, total, 0.3)
    # Audio.
    bed_name, bed = pick_bed(city)
    music = np.zeros((int(total * SR) + SR, 2), np.float32)
    nb = int(t_on * SR) + int(0.6 * SR)
    mix_in(music, fade(bed[:nb], 0.02, 0.6), 0.0, 1.0)
    end_speech = place_radio(tl, music, t_on, total, city, 0.70, t['app_radio'] if 'app_radio' in t else None, 0.9)
    music = fade(music, 0, 0.8)
    music += squeal_track(total, tl.skids)[: len(music)] * 0.5
    raw = os.path.join(tl.dir, 'mix.wav')
    save_wav(raw, music[: int(total * SR)])
    norm = os.path.join(tl.dir, 'mix_norm.wav')
    loudnorm(raw, norm)
    out = os.path.join(A.out, f'tiktok-{city}.mp4')
    tl.render(norm, out)
    return out, dict(bed=bed_name, skids=len(tl.skids), joke=JOKES.get(city), speech_end=end_speech, total=total)


def youtube(names, t):
    W, H = 1920, 1080
    tl = Timeline('youtube', W, H)
    bed_name, bed = pick_bed('montage')
    per, ph = beat_grid(bed, 124)
    bar = per * 4

    def q(d):  # whole beats
        return max(per, round(d / per) * per)

    # Intro over the NYC high shot.
    src, log = clip('nyc_nature_l')
    intro_d = q(4.0)
    tl.add(src, 3.5, intro_d, None, log)
    p = os.path.join(tl.dir, 'intro.png')
    png_card(p, W, H, [t['appTitle'], ' · '.join(names[c] for c in CITIES)], alpha=150)
    tl.overlay(p, 0.0, intro_d - 0.1, 0.4)
    radio_breaks = []
    radio_cities = {'prague', 'tokyo'}
    plan = [('lm', 5.0, 'postcard'), ('drift', 4.0, 'skid'), ('nature', 4.0, 'speed'), ('cockpit', 2.5, 'speed'), ('lm2', 3.5, 'speed')]
    for city in CITIES:
        c0 = tl.t
        for kind, dur, want in plan:
            src, log = clip(f'{city}_{kind}_l')
            d = q(dur)
            tin = best_window(log, d, want, avoid_postcard=(want != 'postcard'))
            tl.add(src, tin, d, None, log)
        if city in radio_cities:
            src, log = clip(f'{city}_radio_l')
            on_evt = next((e['t'] for e in log['events'] if e['kind'] == 'radio'), 0.4)
            station, parts = radio_parts(city)
            talk = sum(len(p[0]) / SR for p in parts) + 0.35
            d = q(1.4 + talk + 1.2)
            tin = max(0, on_evt - 0.5)
            s0 = tl.add(src, tin, min(d, len(log['frames']) / FPS - tin), None, log)
            radio_breaks.append((city, s0 + 0.5, tl.t))
        p = os.path.join(tl.dir, f'title_{city}.png')
        png_title(p, W, H, names[city], t['appTitle'], y=0.5)
        tl.overlay(p, c0 + 0.1, c0 + min(2.0, bar))
    # Outro.
    src, log = clip('hongkong_lm2_l')
    o0 = tl.add(src, 1.0, q(5.0), f'scale={W}:{H},gblur=sigma=10', None)
    total = tl.t
    p = os.path.join(tl.dir, 'end.png')
    png_card(p, W, H, [t['appTitle'], t['introTitle']], alpha=150)
    tl.overlay(p, o0, total, 0.4)
    # Audio: bed with dips for the radio breaks.
    music = np.zeros((int(total * SR) + SR, 2), np.float32)
    b = bed[: len(music)]
    pts = [(0, 1.0)]
    for _, a, z in radio_breaks:
        pts += [(a - 0.05, 1.0), (a + 0.5, 0.0), (z - 0.6, 0.0), (z, 1.0)]
    pts.append((total + 2, 1.0))
    music[: len(b)] += b * env_ramp(len(b), pts)[:, None]
    for city, a, z in radio_breaks:
        place_radio(tl, music, a, z, city, 0.78, t.get('app_radio'), 0.9)
    music = fade(music, 0.0, 2.5)
    music += squeal_track(total, tl.skids)[: len(music)] * 0.5
    raw = os.path.join(tl.dir, 'mix.wav')
    save_wav(raw, music[: int(total * SR)])
    norm = os.path.join(tl.dir, 'mix_norm.wav')
    loudnorm(raw, norm)
    out = os.path.join(A.out, 'metropole-yt.mp4')
    tl.render(norm, out)
    return out, dict(bed=bed_name, beat=per, skids=len(tl.skids), radio=[r[0] for r in radio_breaks], total=total)


def motion(src):
    """Per-frame motion score of a minigame clip (mean abs diff of 36 × 64 greys)."""
    r = subprocess.run(['ffmpeg', '-v', 'error', '-i', src, '-vf', 'scale=36:64,format=gray', '-f', 'rawvideo', '-'], capture_output=True, check=True)
    fr = np.frombuffer(r.stdout, np.uint8).reshape(-1, 64, 36).astype(np.float32)
    d = np.abs(np.diff(fr, axis=0)).mean((1, 2))
    return np.concatenate([[0], d])


def sheet_frames(src, count):
    """Frames of a minigame clip that show a sheet (result "Prohra"/"Výhra", pause), from its json
    (showcase.ts `sheets`), each widened by SHEET_MARGIN_S so a cut never catches one sliding in."""
    bad = np.zeros(count, bool)
    try:
        with open(src[:-4] + '.json') as f:
            idx = json.load(f).get('sheets', [])
    except (OSError, ValueError):
        return bad
    pad = int(SHEET_MARGIN_S * FPS)
    for i in idx:
        bad[max(0, i - pad): i + pad + 1] = True
    return bad


SHEET_MARGIN_S = 0.2


def moments(src, n, dur):
    """n distinct clip start times with the most motion in a `dur` window, never over a result or
    pause sheet (when every window has one, the plain motion pick)."""
    m = motion(src)
    k = max(1, int(dur * FPS))
    if len(m) <= k:
        return [0.0] * n
    base = np.convolve(m, np.ones(k), 'valid')
    bad = np.convolve(sheet_frames(src, len(m)).astype(np.float32), np.ones(k), 'valid') > 0
    if not bad.all():
        base[bad] = -1
    sc = base.copy()
    out = []
    for _ in range(n):
        i = int(np.argmax(sc))
        out.append(i / FPS)
        sc[max(0, i - k): i + k] = -1
        if sc.max() < 0:
            sc = base.copy()
    return out


def strobe(fmt, names, t):
    yt = fmt == 'yt'
    W, H = (1920, 1080) if yt else (1080, 1920)
    tl = Timeline(f'strobe_{fmt}', W, H)
    bed_name, bed = pick_bed('strobe')
    per, ph = beat_grid(bed, 128)
    mgdir = os.path.join(A.work, 'mg')
    games = sorted(f[3:-4] for f in os.listdir(mgdir) if f.startswith('mg_') and f.endswith('.mp4'))
    rnd = random.Random(3)
    order = games[:]
    rnd.shuffle(order)
    # Cut lengths in beats: 2 → 1 → 2/3 (accelerating, ≥ 0.3 s at 128 bpm).
    if yt:
        phases = [(2, 20), (1, 40), (2 / 3, 48)]
    else:
        phases = [(2, 8), (1, 18), (2 / 3, 15)]
    cache = {}

    def take(g):
        if g not in cache:
            cache[g] = moments(os.path.join(mgdir, f'mg_{g}.mp4'), 6, 0.6)
        return cache[g].pop(0) if cache[g] else 1.0

    # Intro: the first beat offset plus 4 beats with the title over the gallery.
    intro_d = ph + per * 4
    src = os.path.join(mgdir, f'mg_{order[0]}.mp4')
    if yt:
        tl.add(src, 0.5, intro_d, f'scale=608:1080,pad={W}:{H}:(ow-iw)/2:0:color=0x1C1C22,gblur=sigma=6')
    else:
        tl.add(src, 0.5, intro_d, f'scale={W}:{H},gblur=sigma=8')
    p = os.path.join(tl.dir, 'intro.png')
    png_card(p, W, H, [t['appTitle'], t['gallery']], alpha=170)
    tl.overlay(p, 0, intro_d, 0.2)
    gi = 0
    cut = 0
    last_flash = -9
    for beats, count in phases:
        for _ in range(count):
            d = per * beats
            if yt:
                gs = [order[(gi + k) % len(order)] for k in range(3)]
                gi += 3
                srcs = [(os.path.join(mgdir, f'mg_{g}.mp4'), take(g)) for g in gs]
                fc = ';'.join(f'[{k}:v]scale=640:1138,crop=640:1080:0:29[p{k}]' for k in range(3)) + ';[p0][p1][p2]hstack=3[v]'
                strip = None
                if beats >= 1:
                    strip = os.path.join(tl.dir, f'lbl3_{cut}.png')
                    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
                    for k, g in enumerate(gs):
                        lp = os.path.join(tl.dir, f'lbl_{g}.png')
                        if not os.path.exists(lp):
                            png_label(lp, 640, 1080, t.get(f'mg_{g}', g), y=0.93)
                        im.alpha_composite(Image.open(lp), (640 * k, 0))
                    im.save(strip)
                s0 = tl.add_multi(srcs, d, fc, strip)
            else:
                g = order[gi % len(order)]
                gi += 1
                lp = None
                if beats >= 1:
                    lp = os.path.join(tl.dir, f'lbl_{g}.png')
                    if not os.path.exists(lp):
                        png_label(lp, W, H, t.get(f'mg_{g}', g), y=0.93)
                s0 = tl.add(os.path.join(mgdir, f'mg_{g}.mp4'), take(g), d, f'scale={W}:{H}:flags=lanczos', None, lp)
            # Flash on every 4th cut, never closer than 0.5 s (≤ 2 flashes per second).
            if cut % 4 == 0 and s0 - last_flash >= 0.5:
                tl.flash(s0)
                last_flash = s0
            cut += 1
    # Outro: 4 beats card.
    src = os.path.join(mgdir, f'mg_{order[-1]}.mp4')
    o0 = tl.add(src, 1.0, per * 4, (f'scale=608:1080,pad={W}:{H}:(ow-iw)/2:0:color=0x1C1C22,gblur=sigma=6' if yt else f'scale={W}:{H},gblur=sigma=8'))
    total = tl.t
    p = os.path.join(tl.dir, 'end.png')
    png_card(p, W, H, [t['appTitle'], f"{len(games)} × {t['gallery'].lower()}" if False else t['gallery'], t['introTitle']], alpha=170)
    tl.overlay(p, o0, total, 0.2)
    music = np.zeros((int(total * SR) + SR, 2), np.float32)
    mix_in(music, bed[: len(music)], 0, 1.0)
    music = fade(music, 0, 1.2)
    raw = os.path.join(tl.dir, 'mix.wav')
    save_wav(raw, music[: int(total * SR)])
    norm = os.path.join(tl.dir, 'mix_norm.wav')
    loudnorm(raw, norm)
    out = os.path.join(A.out, f'minigames-strobe-{"yt" if yt else "tiktok"}.mp4')
    tl.render(norm, out)
    return out, dict(bed=bed_name, beat=per, phase=ph, cuts=cut, games=len(set(order[:gi])) if not yt else min(len(order), gi), flashes=len(tl.flashes), total=total)


def sheet(mp4, out_jpg, cols=6, rows=2):
    dur = float(run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', mp4]).stdout)
    n = cols * rows
    step = dur / (n + 1)
    run(['ffmpeg', '-v', 'error', '-y', '-i', mp4, '-vf', f"fps=1/{step:.3f},scale=320:-1,tile={cols}x{rows}:padding=6:color=0x1C1C22", '-frames:v', '1', out_jpg])


def thumb(mp4, out_jpg, at):
    run(['ffmpeg', '-v', 'error', '-y', '-ss', f'{at:.2f}', '-i', mp4, '-frames:v', '1', '-q:v', '2', out_jpg])


def main():
    global A
    ap = argparse.ArgumentParser()
    ap.add_argument('--repo', required=True)
    ap.add_argument('--work', required=True)
    ap.add_argument('--out', required=True)
    ap.add_argument('--only', default='tiktok,yt,strobe')
    ap.add_argument('--cities', default=','.join(CITIES))
    ap.add_argument('--font', default=FONT, help='TrueType font with Czech and Turkish letters')
    A = ap.parse_args()
    os.makedirs(A.out, exist_ok=True)
    t = i18n()
    names = city_names()
    only = A.only.split(',')
    report = {}
    if 'tiktok' in only:
        for c in A.cities.split(','):
            out, info = tiktok(c, names, t)
            report[out] = info
            print(out, info, flush=True)
    if 'yt' in only:
        out, info = youtube(names, t)
        report[out] = info
        print(out, info, flush=True)
    if 'strobe' in only:
        for f in ('yt', 'tiktok'):
            out, info = strobe(f, names, t)
            report[out] = info
            print(out, info, flush=True)
    for out in report:
        base = out[:-4]
        sheet(out, base + '-sheet.jpg', 6 if 'yt' in out else 8, 2 if 'yt' in out else 1)
        thumb(out, base + '-thumb.jpg', 1.0)
    rp = os.path.join(A.out, 'report.json')
    old = json.load(open(rp)) if os.path.exists(rp) else {}
    old.update(report)
    json.dump(old, open(rp, 'w'), indent=1, ensure_ascii=False, default=str)


if __name__ == '__main__':
    main()
