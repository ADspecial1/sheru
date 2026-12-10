"""Generate images with a local ComfyUI running FLUX.1 schnell (GGUF). Stdlib only.

Models (Apache-2.0, commercial OK) in ~/ComfyUI/models:
  unet/flux1-schnell-Q5_K_S.gguf, text_encoders/clip_l.safetensors,
  text_encoders/t5-v1_1-xxl-encoder-Q5_K_M.gguf, vae/ae.safetensors
Start ComfyUI first:  cd ~/ComfyUI && .venv/bin/python main.py --port 8188

Text to image:  python3 tools/comfy_gen.py -p "prompt" -n 4 -W 832 -H 1216 -o art/concepts/sheru --name sheru_a
Img2img:        python3 tools/comfy_gen.py -p "painted ..." --init render.png --denoise 0.5 -o art/ui
Batch file:     python3 tools/comfy_gen.py --batch art/concepts/sheru/prompts.json
                (a JSON list of objects with the same keys as the flags: p, n, W, H, name, seed, init, denoise, steps, o)
"""
import argparse, json, os, random, time, urllib.parse, urllib.request, uuid

URL = "http://127.0.0.1:8188"


def call(path, data=None, raw=False):
    req = urllib.request.Request(URL + path, data=json.dumps(data).encode() if data is not None else None,
                                 headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=600) as r:
        body = r.read()
    return body if raw else json.loads(body)


def upload(path):
    # multipart upload of the init image to ComfyUI's input folder
    b = uuid.uuid4().hex
    name = os.path.basename(path)
    with open(path, "rb") as f:
        payload = (f"--{b}\r\nContent-Disposition: form-data; name=\"image\"; filename=\"{name}\"\r\n"
                   f"Content-Type: image/png\r\n\r\n").encode() + f.read() + f"\r\n--{b}--\r\n".encode()
    req = urllib.request.Request(URL + "/upload/image", data=payload,
                                 headers={"Content-Type": f"multipart/form-data; boundary={b}"})
    with urllib.request.urlopen(req) as r:
        return json.loads(r.read())["name"]


def graph(prompt, seed, w, h, steps, init=None, denoise=1.0):
    g = {
        "unet": {"class_type": "UnetLoaderGGUF", "inputs": {"unet_name": "flux1-schnell-Q5_K_S.gguf"}},
        "clip": {"class_type": "DualCLIPLoaderGGUF", "inputs": {
            "clip_name1": "clip_l.safetensors", "clip_name2": "t5-v1_1-xxl-encoder-Q5_K_M.gguf", "type": "flux"}},
        "vae": {"class_type": "VAELoader", "inputs": {"vae_name": "ae.safetensors"}},
        "pos": {"class_type": "CLIPTextEncode", "inputs": {"text": prompt, "clip": ["clip", 0]}},
        "neg": {"class_type": "CLIPTextEncode", "inputs": {"text": "", "clip": ["clip", 0]}},
        "ks": {"class_type": "KSampler", "inputs": {
            "model": ["unet", 0], "positive": ["pos", 0], "negative": ["neg", 0], "latent_image": ["lat", 0],
            "seed": seed, "steps": steps, "cfg": 1.0, "sampler_name": "euler", "scheduler": "simple",
            "denoise": denoise}},
        "dec": {"class_type": "VAEDecode", "inputs": {"samples": ["ks", 0], "vae": ["vae", 0]}},
        "save": {"class_type": "SaveImage", "inputs": {"images": ["dec", 0], "filename_prefix": "gen"}},
    }
    if init:
        g["img"] = {"class_type": "LoadImage", "inputs": {"image": upload(init)}}
        g["scale"] = {"class_type": "ImageScale", "inputs": {
            "image": ["img", 0], "upscale_method": "lanczos", "width": w, "height": h, "crop": "center"}}
        g["lat"] = {"class_type": "VAEEncode", "inputs": {"pixels": ["scale", 0], "vae": ["vae", 0]}}
    else:
        g["lat"] = {"class_type": "EmptySD3LatentImage", "inputs": {"width": w, "height": h, "batch_size": 1}}
    return g


def run(job):
    out = job.get("o", "out")
    os.makedirs(out, exist_ok=True)
    base_seed = job.get("seed", random.randint(0, 2**31))
    for i in range(job.get("n", 1)):
        seed = base_seed + i
        g = graph(job["p"], seed, job.get("W", 1024), job.get("H", 1024), job.get("steps", 4),
                  job.get("init"), job.get("denoise", 1.0))
        pid = call("/prompt", {"prompt": g})["prompt_id"]
        t0 = time.time()
        while True:
            h = call(f"/history/{pid}")
            if pid in h:
                break
            time.sleep(2)
        st = h[pid].get("status", {})
        if st.get("status_str") == "error":
            raise SystemExit(f"ComfyUI error: {json.dumps(st)[:2000]}")
        img = h[pid]["outputs"]["save"]["images"][0]
        q = urllib.parse.urlencode({"filename": img["filename"], "subfolder": img["subfolder"], "type": img["type"]})
        dst = os.path.join(out, f"{job.get('name', 'img')}_{seed}.png")
        with open(dst, "wb") as f:
            f.write(call(f"/view?{q}", raw=True))
        print(f"{dst}  ({time.time() - t0:.0f}s)", flush=True)


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("-p"); a.add_argument("-n", type=int, default=1)
    a.add_argument("-W", type=int, default=1024); a.add_argument("-H", type=int, default=1024)
    a.add_argument("--seed", type=int); a.add_argument("--steps", type=int, default=4)
    a.add_argument("--init"); a.add_argument("--denoise", type=float, default=1.0)
    a.add_argument("-o", default="out"); a.add_argument("--name", default="img"); a.add_argument("--batch")
    args = a.parse_args()
    jobs = json.load(open(args.batch)) if args.batch else [
        {k: v for k, v in vars(args).items() if v is not None and k != "batch"}]
    for j in jobs:
        run(j)
