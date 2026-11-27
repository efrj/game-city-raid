#!/bin/zsh
# Abre o City Raid (Godot) no macOS.
cd "$(dirname "$0")"
for app in /Applications/Godot.app /Applications/Godot_mono.app "$HOME/Applications/Godot.app"; do
  if [ -x "$app/Contents/MacOS/Godot" ]; then exec "$app/Contents/MacOS/Godot" --path .; fi
done
echo "Godot 4.7 não encontrado em /Applications."; exit 1
