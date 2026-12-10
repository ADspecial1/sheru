#!/bin/zsh
# Free daily car batch: TRELLIS (HF free quota ≈ 3 cars/day) → finish (tyre-only wheel cut, 15k tris) → Godot import.
# Run from the repo root:  zsh tools/cars_daily.sh      (cars already in art/cars_trellis/ are skipped)
cd "${0:A:h}/.."
before=(art/cars_trellis/*.glb(N:t:r))
~/Tools/trellis-venv/bin/python tools/trellis_cars.py art/cars_input 2>&1 | grep -v -i warn
after=(art/cars_trellis/*.glb(N:t:r))
new=(${after:|before})
if (( ${#new} )); then
  /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/finish_trellis_car.py -- $new 2>&1 | grep FINISHED
  godot --headless --path . --import >/dev/null 2>&1
  echo "new cars: $new"
else
  echo "no new cars today (quota used or all done)"
fi
