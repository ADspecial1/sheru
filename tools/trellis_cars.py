"""Image → 3D for the owner's concept cars via the free TRELLIS Hugging Face Space (MIT model, runs on HF GPUs).
Run: ~/Tools/trellis-venv/bin/python tools/trellis_cars.py <input_dir> [kind ...]  → art/cars_trellis/<kind>.glb
Uses each saved login in turn (~/.cache/huggingface/token.account*, owner's own accounts): when one hits its free
GPU quota it moves to the next; exits 2 when all are used up. Done cars are skipped, so just run again later."""
import os, sys, shutil, glob
from gradio_client import Client, handle_file

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.environ.get("TRELLIS_OUT") or os.path.join(ROOT, "art/cars_trellis")   # weapons: TRELLIS_OUT=art/weapons_trellis
SEED = {"racer": 7}   # kind -> seed when seed 0 gave a broken mesh (racer: ghost side panels)
src = sys.argv[1]
kinds = sys.argv[2:] or sorted(os.path.splitext(f)[0] for f in os.listdir(src) if f.endswith(".png"))
tokens = sorted(glob.glob(os.path.expanduser("~/.cache/huggingface/token.account*")))


def client(tok_file):
    tok = open(tok_file).read().strip()
    try:
        c = Client("trellis-community/TRELLIS", token=tok, verbose=False)
    except TypeError:   # older gradio_client
        c = Client("trellis-community/TRELLIS", hf_token=tok, verbose=False)
    c.predict(api_name="/start_session")
    return c


ti = 0
c = client(tokens[ti])
print("account", os.path.basename(tokens[ti]), flush=True)
for k in kinds:
    dst = os.path.join(OUT, k + ".glb")
    if os.path.exists(dst):
        print("skip", k)
        continue
    print("gen", k, flush=True)
    res = None
    for attempt in range(len(tokens) + 3):
        try:
            img = c.predict(handle_file(os.path.join(src, k + ".png")), api_name="/preprocess_image")
            res = c.predict(handle_file(img), [], SEED.get(k, 0), 7.5, 12, 3.0, 12, "stochastic", 0.9, 2048,
                            api_name="/generate_and_extract_glb")
            break
        except Exception as e:
            msg = str(e)
            print("  try", attempt, os.path.basename(tokens[ti]), msg[:160], flush=True)
            if "quota" in msg.lower():
                ti += 1
                if ti >= len(tokens):
                    print("all accounts used up", flush=True)
                    sys.exit(2)
                c = client(tokens[ti])
                print("account", os.path.basename(tokens[ti]), flush=True)
            # FileNotFoundError / timeouts: the Space hiccups, just retry
    if res is None:
        print("FAILED", k, flush=True)
        continue
    glb = res[2] if isinstance(res[2], str) else res[1]
    shutil.copy(glb, dst)
    vid = res[0]["video"] if isinstance(res[0], dict) else res[0]
    if vid and os.path.exists(vid):
        shutil.copy(vid, os.path.join(OUT, k + "_preview.mp4"))
    print("OK", k, os.path.getsize(dst) // 1024, "KB", flush=True)
