"""Makes the page render.js draws on: the dump, the pictures in assets/ and the two fonts, all inside one HTML file.

    python page.py <data.json> <out.html> <chat font .ttf>
"""
import base64
import json
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MONO = os.path.join(HERE, "..", "..", "media", "JetBrainsMono-Regular.ttf")

data_path, out_path, chat_font = sys.argv[1:4]


def b64(path):
    with open(path, "rb") as f:
        return base64.b64encode(f.read()).decode()


def png_size(path):
    with open(path, "rb") as f:
        head = f.read(24)
    return struct.unpack(">II", head[16:24])


assets = {}
for name in sorted(os.listdir(os.path.join(HERE, "assets"))):
    if name.endswith(".png"):
        path = os.path.join(HERE, "assets", name)
        w, h = png_size(path)
        assets[name[:-4]] = {"src": "data:image/png;base64," + b64(path), "w": w, "h": h}

with open(data_path, encoding="utf-8") as f:
    data = f.read()
with open(os.path.join(HERE, "render.js"), encoding="utf-8") as f:
    js = f.read()

# 0.834px: one screen pixel at device scale 1.2
html = f"""<!DOCTYPE html><html><head><meta charset="utf-8"><title>Addon Overlap</title><style>
@font-face{{font-family:Chat;src:url(data:font/ttf;base64,{b64(chat_font)})}}
@font-face{{font-family:JBM;src:url(data:font/ttf;base64,{b64(MONO)})}}
html,body{{margin:0;padding:0;background:#000;width:860px;height:670px;overflow:hidden}}
#win{{position:absolute;left:0;top:0;width:860px;height:670px;background:rgb(30,32,37);box-sizing:border-box;
  border:0.834px solid rgb(0,196,250);overflow:hidden;font-family:Chat}}
.t{{position:absolute;white-space:pre-wrap;text-shadow:1px 1px 0 #000;margin:0;word-break:normal}}
.ico{{vertical-align:middle;position:relative;top:-1px}}
.sel{{background:rgba(70,90,150,0.55)}}
</style></head><body><div id="win"></div>
<script>const DATA = {data};
const ASSETS = {json.dumps(assets)};</script>
<script>{js}</script></body></html>"""
with open(out_path, "w", encoding="utf-8") as f:
    f.write(html)
