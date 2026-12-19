#!/bin/zsh
# Regression check (2026-12-13): a UI card drawn in _draw() must not render as a WHITE box.
# Cause was load() into a local inside _draw() (texture freed before the frame renders); fix = UIKit.tex() cache.
# Run from the repo root: tools/checks/ui_texture_check.sh   → prints PASS/FAIL
T=$(mktemp -d)
cat > _uitex_tmp.gd <<'GD'
extends SceneTree
class Pane extends Control:
	func _draw():
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.1, 0.12))
		draw_texture_rect(UIKit.tex("res://assets/ui/weapons/talwar.png"), Rect2(20, 20, 300, 300), false)
func _init():
	var p := Pane.new()
	p.size = Vector2(1280, 720)
	root.add_child.call_deferred(p)
GD
godot --always-on-top --path . -s _uitex_tmp.gd --write-movie $T/f.png --fixed-fps 4 --quit-after 3 > $T/log 2>&1
rm -f _uitex_tmp.gd _uitex_tmp.gd.uid
python3 -c "
from PIL import Image
p=Image.open('$T/f00000002.png').convert('RGB').getpixel((170,170))
print('PASS' if p!=(255,255,255) else 'FAIL: white card', p)"
rm -rf $T
