#!/bin/sh
# Rebuild Sheru (body + clothes + head), import, take photos into $1 (default OUT/sheru).
cd "$(dirname "$0")/.." || exit 1
O=${1:-OUT/sheru}; mkdir -p "$O"; B="/Applications/Blender.app/Contents/MacOS/Blender -b"
# second argument: photos = no rebuild, import = only import + photos, head = only the head
if [ "$2" != photos ]; then
if [ "$2" = "" ]; then $B art/wardrobe/sheru_base.blend -P tools/sheru_suit.py > "$O/suit.log" 2>&1
$B art/wardrobe/sheru_base_slim.blend -P tools/make_wardrobe.py -- . > "$O/wardrobe.log" 2>&1 & fi
[ "$2" = import ] || $B art/wardrobe/sheru_base_slim.blend -P tools/sheru_head.py > "$O/head.log" 2>&1 & wait
grep -h 'Error\|WROTE\|TRIS' "$O"/*.log | grep -v bl_rna
$B art/head_v3/sheru_v3.blend -P tools/make_heads.py > "$O/heads.log" 2>&1; grep '^.heads\|Error' "$O/heads.log" | grep -v bl_rna
lockf -t 60 /tmp/sheru_render.lock perl -e 'alarm 60; exec @ARGV' godot --headless --path . --import > "$O/import.log" 2>&1
fi
lockf -t 60 /tmp/sheru_render.lock godot --path . --audio-driver Dummy --resolution 192x108 --quit-after 3000 res://tools/sheru_shots.tscn -- "$O" ${3:-lion} 2>&1 | grep -A3 'SCRIPT ERR\|Parse Error\|^ERROR'
~/Tools/trellis-venv/bin/python - "$O" <<'P'
import sys,glob
from PIL import Image
o=sys.argv[1]; f=sorted(glob.glob(o+'/[a-j]_*.png')); W=Image.new('RGB',(5*480,2*587))
for i,p in enumerate(f): W.paste(Image.open(p).convert('RGB').resize((480,587),Image.LANCZOS),(i%5*480,i//5*587))
W.save(o+'/sheet.jpg',quality=93)
P
