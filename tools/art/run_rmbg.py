#!/usr/bin/env python3
"""Odstranění pozadí (BiRefNet-general, MIT/Apache) přes ComfyUI-RMBG. Vstupní PNG zkopíruje do input/,
výsledek (RGBA) uloží do --out se stejnou relativní cestou. Hotové přeskakuje.
  python3 run_rmbg.py --src png/npc --out alpha/npc --comfy-input /path/to/ComfyUI/input
  python3 run_rmbg.py --src png/npc --out alpha/npc --base http://HOST:8188   (bez --comfy-input: nahraje přes /upload/image)
"""
import argparse, json, os, shutil, sys, time, uuid, urllib.parse, urllib.request

BASE = os.environ.get("COMFY_BASE", "http://127.0.0.1:8188")


def upload(path, name):
    """Nahraje PNG do ComfyUI input/gtt_rmbg/ přes /upload/image (když vstupní složka není dostupná lokálně)."""
    b = uuid.uuid4().hex
    body = b"".join([
        f"--{b}\r\nContent-Disposition: form-data; name=\"subfolder\"\r\n\r\ngtt_rmbg\r\n".encode(),
        f"--{b}\r\nContent-Disposition: form-data; name=\"overwrite\"\r\n\r\ntrue\r\n".encode(),
        f"--{b}\r\nContent-Disposition: form-data; name=\"image\"; filename=\"{name}\"\r\n"
        "Content-Type: image/png\r\n\r\n".encode(), open(path, "rb").read(), f"\r\n--{b}--\r\n".encode()])
    req = urllib.request.Request(BASE + "/upload/image", data=body,
                                 headers={"Content-Type": f"multipart/form-data; boundary={b}"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.loads(r.read())


def call(path, body=None):
    req = urllib.request.Request(BASE + path, data=json.dumps(body).encode() if body else None,
                                 headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.loads(r.read())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--comfy-input", help="lokálně dostupná složka ComfyUI input; bez ní upload přes API")
    ap.add_argument("--base", help="ComfyUI URL (výchozí env COMFY_BASE nebo 127.0.0.1:8188)")
    ap.add_argument("--front", action="store_true",
                    help="zařadit na začátek fronty ComfyUI (BiRefNet trvá ~1 s, nečeká za dlouhými rendery)")
    a = ap.parse_args()
    global BASE
    BASE = (a.base or BASE).rstrip("/")
    files = sorted(os.path.relpath(os.path.join(d, f), a.src) for d, _, fs in os.walk(a.src) for f in fs if f.endswith(".png"))
    todo = [f for f in files if not os.path.exists(os.path.join(a.out, f))]
    print(json.dumps({"todo": len(todo), "skipped": len(files) - len(todo)}), flush=True)
    stage = os.path.join(a.comfy_input, "gtt_rmbg") if a.comfy_input else None
    if stage:
        os.makedirs(stage, exist_ok=True)
    ok = failed = 0
    # All prompts go to the queue first, then the results are collected: with --front the whole batch
    # waits for at most one running render instead of one per image.
    queued = []
    for rel in todo:
        flat = rel.replace("/", "_")
        if stage:
            shutil.copy(os.path.join(a.src, rel), os.path.join(stage, flat))
        else:
            upload(os.path.join(a.src, rel), flat)
        wf = {
            "i": {"class_type": "LoadImage", "inputs": {"image": f"gtt_rmbg/{flat}"}},
            "r": {"class_type": "BiRefNetRMBG", "inputs": {"image": ["i", 0], "model": "BiRefNet-general",
                  "sensitivity": 1.0, "mask_blur": 0, "mask_offset": 0, "invert_output": False,
                  "refine_foreground": True, "background": "Alpha"}},
            "s": {"class_type": "SaveImage", "inputs": {"images": ["r", 0], "filename_prefix": "gtt_rmbg/" + flat[:-4]}},
        }
        try:
            queued.append((rel, flat, call("/prompt", {"prompt": wf, "front": a.front})["prompt_id"]))
        except Exception as e:
            failed += 1
            print(json.dumps({"name": rel, "error": str(e)}), flush=True)
    t0 = time.time()
    for rel, flat, pid in queued:
        try:
            while True:
                h = call("/history/" + pid).get(pid)
                if h or time.time() - t0 > 1800:
                    break
                time.sleep(0.5)
            imgs = [i for o in (h or {}).get("outputs", {}).values() for i in o.get("images", [])]
            if not imgs:
                raise RuntimeError(json.dumps((h or {}).get("status")))
            i = imgs[0]
            q = urllib.parse.urlencode({"filename": i["filename"], "subfolder": i["subfolder"], "type": i["type"]})
            dst = os.path.join(a.out, rel)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            with urllib.request.urlopen(BASE + "/view?" + q, timeout=60) as r, open(dst + ".tmp", "wb") as f:
                f.write(r.read())
            os.replace(dst + ".tmp", dst)
            ok += 1
            print(json.dumps({"done": rel}), flush=True)
        except Exception as e:
            failed += 1
            print(json.dumps({"name": rel, "error": str(e)}), flush=True)
        finally:
            if stage:
                os.remove(os.path.join(stage, flat))
    print(json.dumps({"images": {"ok": ok, "failed": failed}}), flush=True)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
