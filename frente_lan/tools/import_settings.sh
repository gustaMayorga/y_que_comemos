#!/bin/sh
# Texturas 3D: compresión de GPU + mipmaps (menos memoria y sin parpadeo a lo lejos). Requiere una importación previa.
for f in assets/env/*.import assets/soldier/*.import; do
	sed -i 's#^compress/mode=.*#compress/mode=2#; s#^mipmaps/generate=.*#mipmaps/generate=true#; s#^detect_3d/compress_to=.*#detect_3d/compress_to=0#' "$f"
	case "$f" in *_n.jpg.import|*normal.png.import) sed -i 's#^compress/normal_map=.*#compress/normal_map=1#' "$f";; esac
done
