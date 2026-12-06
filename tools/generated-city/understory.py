"""Place non-colliding plants on the baked grass surface."""
from collections import defaultdict
import math

import numpy as np
from shapely import points
from shapely.strtree import STRtree


class Understory:
    def __init__(self, buildings, roads, river, fields):
        self.obstacles = STRtree([*buildings, *roads, river, *fields])
        self.tiles = defaultdict(list)

    def scatter(self, tile, grass):
        x, z = tile
        if not ((-8 <= x <= 3 and -3 <= z <= 3) or (-13 <= x <= -9 and 0 <= z <= 3)):
            return
        if not grass:
            return

        triangles = np.concatenate([vertices for vertices, _ in grass]).reshape(-1,3,3)
        first = triangles[:,1] - triangles[:,0]
        second = triangles[:,2] - triangles[:,0]
        normal = np.cross(first, second)
        plan_area = abs(normal[:,1])*.5
        walkable = plan_area > np.linalg.norm(normal, axis=1)*.32
        weights = plan_area * walkable
        count = min(2800, math.ceil(weights.sum()/26.0))
        if count == 0:
            return

        rng = np.random.default_rng((x + 40)*1000 + z + 40)
        index = rng.choice(len(triangles), size=count, p=weights/weights.sum())
        u = np.sqrt(rng.random(count))
        v = rng.random(count)
        positions = triangles[index,0] + first[index]*(u*(1-v))[:,None] + second[index]*(u*v)[:,None]
        candidates = points(positions[:,[0,2]])
        blocked, _ = self.obstacles.query(candidates, predicate="dwithin", distance=1.15)
        keep = np.ones(count, dtype=bool)
        keep[blocked] = False
        positions = positions[keep]

        for position, chance, size in zip(positions, rng.random(len(positions)), rng.random(len(positions))):
            if chance >= .45:
                continue
            kind = 2 if chance < .009 else (1 if chance < .17 else 0)
            if kind == 1:
                size = .75 + size*.8
            elif kind == 2:
                size = .36 + size*.33
            else:
                size = .35 + size*.59
            self.tiles[f"{x}_{z}"].append([*[round(float(v),2) for v in position],kind,round(size,2)])
