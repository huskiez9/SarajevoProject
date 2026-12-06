"""Remove generated grass, shrubs and added trees from finished hardscape."""
import argparse
import json
import struct
from pathlib import Path

import numpy as np
from shapely import points, polygons
from shapely.strtree import STRtree

HARD = {"Pavers","Setts","Asphalt","Bridge","SquarePaving","ChessLight","ChessDark",
        "HallSteps","ParkingSurface","CourtSurface","PlayGravel","StadiumWall",
        "TerraceConcrete","KosevoSeats","GrbavicaSeats","TramInset"}


def paving(path):
    if not path.exists():
        return []
    with path.open("rb") as file:
        header = file.read(20)
        doc = json.loads(file.read(struct.unpack_from("<I",header,12)[0]))
        file.read(8)
        data = file.read()

    def read(index, width):
        accessor = doc["accessors"][index]
        view = doc["bufferViews"][accessor["bufferView"]]
        dtype = {5126:"<f4",5123:"<u2",5125:"<u4"}[accessor["componentType"]]
        offset = view.get("byteOffset",0)+accessor.get("byteOffset",0)
        return np.frombuffer(data,dtype,accessor["count"]*width,offset).reshape(-1,width)

    out = []
    for primitive in doc["meshes"][0]["primitives"]:
        if doc["materials"][primitive["material"]]["name"] not in HARD:
            continue
        xyz = read(primitive["attributes"]["POSITION"],3)
        indices = read(primitive["indices"],1).reshape(-1,3)
        tri = xyz[indices]
        cross = np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])
        keep = cross[:,1] > .48 * np.linalg.norm(cross,axis=1)
        if np.any(keep):
            out.append(tri[keep])
    return out


def clean(city):
    inputs = [city/"urban_plants.json",city/"neighborhoods.json"]
    data = [json.loads(p.read_text()) if p.exists() else {} for p in inputs]
    removed = 0
    for tile in sorted(set().union(*data)):
        if not any(index.get(tile) for index in data):
            continue
        triangles = [*paving(city/"districts"/f"{tile}.glb"),
                     *paving(city/"neighborhoods"/f"{tile}.glb")]
        if not triangles:
            continue
        tri = np.concatenate(triangles)
        tree = STRtree(polygons(tri[:,:,[0,2]]))
        low,high = tri[:,:,1].min(axis=1),tri[:,:,1].max(axis=1)
        for index in data:
            rows = index.get(tile,[])
            if not rows:
                continue
            coords = np.asarray(rows)
            plant,face = tree.query(points(coords[:,[0,2]]),predicate="dwithin",distance=.17)
            # Keep plants under genuinely elevated bridges and other walkways.
            height = coords[plant,1]
            drop = set(plant[(height >= low[face]-.42)&(height <= high[face]+.28)])
            removed += len(drop)
            index[tile] = [row for i,row in enumerate(rows) if i not in drop]

    for path,index in zip(inputs,data):
        if path.exists():
            path.write_text(json.dumps(index,separators=(",",":")))
    print(f"Removed {removed} generated plants from hardscape")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("city",type=Path)
    clean(parser.parse_args().city)
