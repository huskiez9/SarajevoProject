"""Render the game's north-up map from the cached OpenStreetMap extract."""
import argparse
import json
import pickle
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = (4096, 3072)
ORIGIN = (15360, 9216)
SCALE = 6


def screen(x, z):
    return ((x + ORIGIN[0]) / SCALE, (z + ORIGIN[1]) / SCALE)


def render(cache, flow, target):
    roads, features, *_ = pickle.loads(cache.read_bytes())
    image = Image.new("RGB", SIZE, "#e0cfa7")
    draw = ImageDraw.Draw(image)
    for polygon, tags in features:
        color = None
        if tags.get("natural") == "water":
            color = "#7c9b9e"
        elif tags.get("natural") in ("wood", "scrub") or tags.get("landuse") in ("forest","grass","recreation_ground") or tags.get("leisure") in ("park","garden"):
            color = "#afb38e"
        if color:
            draw.polygon([screen(*p) for p in polygon.exterior.coords], fill=color)
    for polygon, tags in features:
        if "building" in tags and tags["building"] != "no" and "building:part" not in tags:
            draw.polygon([screen(*p) for p in polygon.exterior.coords], fill="#ab967a")
    current_sections = {tuple(row) for rows in json.loads(flow.read_text()).values() for row in rows}
    for x,z,dx,dz,river in current_sections:
        draw.line([screen(x-dx*3,z-dz*3),screen(x+dx*3,z+dz*3)], fill="#7c9b9e",
                  width=4 if river=="Bosna" else 3)
    minor = {"footway","path","steps","track","cycleway"}
    major = {"motorway","trunk","primary","secondary","tertiary"}
    for order in (minor,None,major):
        for line, tags in roads:
            kind = tags["highway"]
            if (order is None and kind in (minor | major)) or (order is not None and kind not in order):
                continue
            draw.line([screen(*p) for p in line.coords],
                      fill="#735c46" if order is major else ("#bca47e" if order is minor else "#90765e"),
                      width=2 if order is major else 1, joint="curve")
    image.save(target,optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("features", type=Path)
    parser.add_argument("river_flows", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    render(args.features,args.river_flows,args.output)
