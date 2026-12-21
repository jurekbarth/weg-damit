#!/bin/zsh
set -eu
mkdir -p build/Mark.iconset
swift -module-cache-path "$XDG_CACHE_HOME/wegdamit" Icon.swift
for size in 16 32 128 256 512; do
  sips -z $size $size build/mark.png --out build/Mark.iconset/icon_${size}x${size}.png >/dev/null
  sips -z $((2*size)) $((2*size)) build/mark.png --out build/Mark.iconset/icon_${size}x${size}@2x.png >/dev/null
done
iconutil -c icns build/Mark.iconset -o build/Mark.icns
