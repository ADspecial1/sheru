#!/bin/zsh
# Rewrites scripts/world_files.gd from what the open world really loads. Run from the project folder.
f=scripts/world_files.gd; head -3 $f > /tmp/wf.gd
godot --headless --audio-driver Dummy --path . --quit-after 200 --verbose -- --screen=freeroam --auto 2>&1 | grep -a 'Loading resource: res://assets' | sed 's/.*res:/res:/' | grep -E '\.glb$|/world/tex/.*\.(jpg|png)$|\.hdr$' | sort -u | sed 's/.*/\t"&",/' >> /tmp/wf.gd
echo ']' >> /tmp/wf.gd; mv /tmp/wf.gd $f; wc -l $f
