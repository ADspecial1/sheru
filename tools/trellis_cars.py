"""Image → 3D for the owner's concept cars via the free TRELLIS Hugging Face Space (MIT model, runs on HF GPUs).
Run: ~/Tools/trellis-venv/bin/python tools/trellis_cars.py <input_dir> [kind ...]  → art/cars_trellis/<kind>.glb
Free accounts get a few GPU minutes per day: on a quota error it stops; run again later (done cars are skipped)."""
import os, sys, shutil, glob
from gradio_client import Client, handle_file
from huggingface_hub import get_token

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "art/cars_trellis")
src = sys.argv[1]
kinds = sys.argv[2:] or sorted(os.path.splitext(f)[0] for f in os.listdir(src) if f.endswith(".png"))
try:
    c = Client("trellis-community/TRELLIS", token=get_token(), verbose=False)
except TypeError:   # older gradio_client
    c = Client("trellis-community/TRELLIS", hf_token=get_token(), verbose=False)
c.predict(api_name="/start_session")
for k in kinds:
    dst = os.path.join(OUT, k + ".glb")
    if os.path.exists(dst):
        print("skip", k)
        continue
    print("gen", k, flush=True)
    try:
        img = c.predict(handle_file(os.path.join(src, k + ".png")), api_name="/preprocess_image")
        res = c.predict(handle_file(img), [], 0, 7.5, 12, 3.0, 12, "stochastic", 0.9, 2048,
                        api_name="/generate_and_extract_glb")
    except Exception as e:
        print("FAILED", k, str(e)[:300], flush=True)
        if "quota" in str(e).lower() or "gpu" in str(e).lower():
            sys.exit(2)
        continue
    glb = res[2] if isinstance(res[2], str) else res[1]
    shutil.copy(glb, dst)
    vid = res[0]["video"] if isinstance(res[0], dict) else res[0]
    if vid and os.path.exists(vid):
        shutil.copy(vid, os.path.join(OUT, k + "_preview.mp4"))
    print("OK", k, os.path.getsize(dst) // 1024, "KB", flush=True)
