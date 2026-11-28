#!/bin/bash
# Downloads godot-cpp (MIT, Godot Engine contributors) at the version used by Pinball Editor 2D, next to this script.
set -e
cd "$(dirname "$0")"
[ -d godot-cpp ] || git clone --depth 1 --branch godot-4.5-stable https://github.com/godotengine/godot-cpp.git godot-cpp
echo "godot-cpp ready: $(git -C godot-cpp log --oneline | head -1)"
