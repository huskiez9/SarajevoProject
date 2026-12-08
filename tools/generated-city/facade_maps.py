"""Bake plot material seeds and a low-cost streetlamp spill map."""
import argparse
import json
import math
from pathlib import Path
import pickle

import numpy as np
from PIL import Image, ImageDraw


def plot_map(features, output):
    # Shader reads one nearest-filtered byte per plot, including across its corners.
    atlas = Image.new("L", (4096,3072))
    draw = ImageDraw.Draw(atlas)
    for polygon,tags in features:
        if tags.get("building") in (None,"no") or tags.get("building:part"):
            continue
        x,z = polygon.representative_point().coords[0]
        if not (-8015 < x < 2255 and -3015 < z < 4695):
            continue
        seed = 1 + abs(round(x*2849.4 + z*911.7)) % 255
        def point(coord):
            return (coord[0]+8000)/2.5, (coord[1]+3000)/2.5
        draw.polygon([point(at) for at in polygon.exterior.coords],fill=seed)
        for hole in polygon.interiors:
            draw.polygon([point(at) for at in hole.coords],fill=0)
    atlas.save(output/"facade_plots.png", optimize=True)


def lamp_map(rows, output):
    # A second channel records the lamp's ground elevation, premultiplied by spill.
    width,height = 6144,3456
    scale = 3.2
    spill = np.zeros((height,width),np.float32)
    elevation = np.zeros_like(spill)
    for x,y,z,angle,head_height,*_ in rows:
        arm = .48 if head_height < 5 else 1.02
        reach = arm + head_height * .22
        cx = (x + math.sin(angle)*reach + 15400)/scale
        cz = (z + math.cos(angle)*reach + 6400)/scale
        radius = max(8.2,min(16.0,head_height*1.64))/scale
        x0,x1 = max(0,math.floor(cx-radius)), min(width,math.ceil(cx+radius))
        z0,z1 = max(0,math.floor(cz-radius)), min(height,math.ceil(cz+radius))
        if x0 >= x1 or z0 >= z1:
            continue
        dx,dz = np.meshgrid(np.arange(x0,x1)+.5-cx,np.arange(z0,z1)+.5-cz)
        spot = np.maximum(0,1-(dx*dx+dz*dz)/(radius*radius))**1.9
        existing = spill[z0:z1,x0:x1]
        selected = spot > existing
        existing[selected] = spot[selected]
        elev = elevation[z0:z1,x0:x1]
        elev[selected] = np.clip((y+24)/256,0,1)*spot[selected]
    png = np.stack((spill,elevation,np.zeros_like(spill)),axis=2)
    Image.fromarray(np.round(png*255).astype(np.uint8),mode="RGB").save(
        output/"lamp_spill.png", optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("features",type=Path)
    parser.add_argument("city",type=Path)
    args = parser.parse_args()
    directory = args.city/"materials"
    _,features,*_ = pickle.loads(args.features.read_bytes())
    plot_map(features,directory)
    lamps = json.loads((args.city/"civic"/"street_lamps.json").read_text())
    lamp_map((row for tile in lamps.values() for row in tile),directory)
