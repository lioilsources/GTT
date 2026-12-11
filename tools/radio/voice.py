#!/usr/bin/env python3
"""Records the radio's spoken word offline (specs/radiotalk.md v2 "Obsah").

Reads every content/radio/jokes.<city>.yaml and synthesises its intros and jokes with the voice
given in the file through the SPARK TTS services (lease `tts` with sparkctl first; reach them with
`ssh -N -L 18102:localhost:8102 -L 18103:localhost:8103 -L 18104:localhost:8104 spark`). Each clip
is loudness-normalised (ffmpeg loudnorm, -16 LUFS, true peak -1.5 dBTP), padded with 0.15 s and
written as MP3 mono 24 kHz 40 kbit/s to assets/radio/<dir>/<id>.mp3, where <dir> is the city id
(or the file's `dir`, the language folder of the clips recorded under version 1). A file with
`voiced: false` is skipped and its city stays out of assets/radio/talk.json, which lists the clips
per city. Nothing runs at game time (R9).

  python3 tools/radio/voice.py [--only prague,london] [--force]

An item may set `seed` (default 7) when a take came out wrong; delete its file and run again.
"""
import argparse
import json
import os
import subprocess
import sys
import tempfile
import urllib.request
import uuid

import yaml

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
PORTS = {'kokoro': 18102, 'piper': 18102, 'xtts': 18103, 'chatterbox': 18104}


def synth(voice: dict, text: str, seed: int = 7) -> bytes:
    req = {'text': text, 'model': voice['model'], 'voice': voice['voice'], 'language': voice['language'],
           'speed': voice.get('speed', 1.0), 'seed': seed}
    if voice['engine'] == 'chatterbox':
        req['params'] = {'exaggeration': 0.55, 'cfg_weight': 0.5}
    boundary = uuid.uuid4().hex
    body = (f'--{boundary}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{json.dumps(req)}\r\n'
            f'--{boundary}--\r\n').encode()
    r = urllib.request.Request(f"http://127.0.0.1:{PORTS[voice['engine']]}/synthesize", data=body,
                               headers={'Content-Type': f'multipart/form-data; boundary={boundary}'})
    with urllib.request.urlopen(r, timeout=600) as resp:
        return resp.read()


def encode(wav: bytes, out: str) -> None:
    with tempfile.NamedTemporaryFile(suffix='.wav') as f:
        f.write(wav)
        f.flush()
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f.name, '-af',
                        'adelay=150|150,apad=pad_dur=0.15,loudnorm=I=-16:TP=-1.5:LRA=11',
                        '-ac', '1', '-ar', '24000', '-codec:a', 'libmp3lame', '-b:a', '40k', out], check=True)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument('--only', default='')
    ap.add_argument('--force', action='store_true')
    a = ap.parse_args()
    only = set(filter(None, a.only.split(',')))
    manifest = {'cities': {}}
    src_dir = os.path.join(ROOT, 'content', 'radio')
    for name in sorted(os.listdir(src_dir)):
        if not (name.startswith('jokes.') and name.endswith('.yaml')):
            continue
        src = yaml.safe_load(open(os.path.join(src_dir, name), encoding='utf-8'))
        city = src['city']
        assert name == f'jokes.{city}.yaml', name
        if not src.get('voiced', True):
            continue
        folder = src.get('dir', city)
        out_dir = os.path.join(ROOT, 'assets', 'radio', folder)
        os.makedirs(out_dir, exist_ok=True)
        entry = {'lang': src['lang'], 'intros': [], 'jokes': []}
        for kind in ['intros', 'jokes']:
            for item in src[kind]:
                rel = f"radio/{folder}/{item['id']}.mp3"
                path = os.path.join(ROOT, 'assets', rel)
                if (not only or city in only) and (a.force or not os.path.exists(path)):
                    print(f'{city} {item["id"]}: {item["text"]}', file=sys.stderr)
                    encode(synth(src['voice'], item['text'], item.get('seed', 7)), path)
                entry[kind].append(rel)
        manifest['cities'][city] = entry
    with open(os.path.join(ROOT, 'assets', 'radio', 'talk.json'), 'w', encoding='utf-8') as f:
        json.dump(manifest, f, indent=1, ensure_ascii=False)
        f.write('\n')


if __name__ == '__main__':
    main()
