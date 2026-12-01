#!/bin/sh
# Rebuild the .qsb shader packs used by the Faulty Terminal wallpaper.
# Qt 6 ShaderEffect only loads shaders preprocessed with qsb.
set -e
here=$(dirname "$0")
cd "$here/contents/ui/shaders"
for f in *.frag *.vert; do
    [ -e "$f" ] || continue
    /usr/lib/qt6/bin/qsb --qt6 -o "$f.qsb" "$f"
done
