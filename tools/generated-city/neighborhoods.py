"""Bake mapped public spaces and small, inferred residential yards."""
import json
import math
from collections import defaultdict
from pathlib import Path

import numpy as np
import osmium
from shapely import make_valid, points
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union
from shapely.strtree import STRtree


def land_use(tags):
    if tags.get("leisure") == "playground":
        return "PlayGravel"
    if tags.get("leisure") == "pitch":
        sport = tags.get("sport", "")
        surface = tags.get("surface", "")
        if surface in ("asphalt", "concrete", "tartan", "paved", "acrylic") or sport in ("basketball","tennis"):
            return "CourtSurface"
        if surface in ("clay", "ground", "gravel"):
            return "PlayGravel"
        return "SportsTurf"
    if tags.get("amenity") == "parking" and tags.get("parking") not in ("underground", "multi-storey", "rooftop", "street_side", "lane"):
        return "ParkingSurface"
    if tags.get("landuse") in ("orchard", "allotments") or tags.get("leisure") == "garden":
        return "GardenGround"
    if tags.get("landuse") == "cemetery" or tags.get("amenity") == "grave_yard":
        return "QuietGround"
    if tags.get("leisure") in ("park", "recreation_ground") or tags.get("landuse") == "recreation_ground":
        return "NeighborhoodLawn"
    return None


class Spaces(osmium.SimpleHandler):
    def __init__(self, local, get_coords, extent):
        super().__init__()
        self.local = local
        self.get_coords = get_coords
        self.extent = extent
        self.areas = []
        self.play_points = []

    def node(self, node):
        if node.tags.get("leisure") == "playground" and node.location.valid():
            point = Point(*self.local(node.lon, node.lat))
            if self.extent.covers(point):
                self.play_points.append(point)

    def area(self, area):
        material = land_use(area.tags)
        if material is None:
            return
        for outer in area.outer_rings():
            shell = self.get_coords(outer)
            if len(shell) < 4:
                continue
            holes = [coords for ring in area.inner_rings(outer) if len(coords := self.get_coords(ring)) >= 4]
            footprint = make_valid(Polygon(shell, holes))
            if footprint.area >= 14 and footprint.intersects(self.extent):
                self.areas.append((footprint, material))


def clearance(index, footprint, margin=0):
    ids = index.query(footprint, predicate="dwithin", distance=margin)
    if not len(ids):
        return footprint
    obstacles = unary_union(index.geometries.take(ids))
    return footprint.difference(obstacles.buffer(margin) if margin else obstacles)


def frame(footprint):
    rect = footprint.minimum_rotated_rectangle
    if rect.geom_type != "Polygon":
        return None
    corners = np.asarray(rect.exterior.coords[:4])
    edges = np.roll(corners,-1,axis=0)-corners
    sizes = np.linalg.norm(edges,axis=1)
    long = int(np.argmax(sizes))
    axis = edges[long]/sizes[long]
    return np.asarray(rect.centroid.coords[0]), axis, np.array([-axis[1],axis[0]]), sizes[long], sizes.min()


def rectangle(center, along, across, length, width):
    return Polygon([center+along*x+across*z for x,z in
                    ((-length/2,-width/2),(length/2,-width/2),(length/2,width/2),(-length/2,width/2))])


def bake(context, output):
    """Write optional district overlays without rewriting the city meshes."""
    import details
    import rivers

    bounds, tile_size, elevation, add, drape, polygons, key = [
        context[name] for name in ("bounds","TILE","elevation","add","drape","polygons","key")]
    features, roads = context["features"], context["roads"]
    build_extent = context["extent"]
    spaces = Spaces(context["local"], context["get_coords"], build_extent)
    spaces.apply_file(str(context["WORK"] / "bosnia-clean.pbf"), locations=True, idx="flex_mem",
                      filters=[osmium.filter.KeyFilter("amenity","leisure","landuse","type")])
    buildings = STRtree([p for p,t in features if t.get("building") not in (None,"no") or "building:part" in t])
    blocks = []
    for line, tags in roads:
        _, _, half, left, right, sidewalk, *_ = context["road_geometry"](line,tags)
        blocks.append(line.buffer(half + sidewalk * (left or right) + .24, cap_style=2, quad_segs=2))
    roads_index = STRtree(blocks)
    walks_index = STRtree([line for line,tags in roads if tags["highway"] in
                          ("residential","unclassified","living_street","service","tertiary","pedestrian","footway")])
    protected = STRtree([rivers.channel_polygon, context["civic_square"].buffer(8),
                         box(-1735,-1895,-1515,-1685), box(-3570,1082,-3310,1262),
                         *[p for p,t in features if t.get("natural") == "water"
                           or (t.get("area") == "yes" and t.get("highway") in context["footways"])]])
    parks = STRtree([p for p,kind in spaces.areas if kind == "NeighborhoodLawn"])
    existing_roots = []
    for tile_file in (context["WORK"] / "metric-project" / "city" / "districts").glob("*.json"):
        existing_roots.extend((row[0],row[2]) for row in json.loads(tile_file.read_text()))
    tree_index = STRtree(points(existing_roots))
    specific = STRtree([p for p,kind in spaces.areas if kind != "NeighborhoodLawn"])
    for at in spaces.play_points:
        if not specific.query(at,predicate="dwithin",distance=10).size:
            spaces.areas.append((at.buffer(5.2,quad_segs=3),"PlayGravel"))
    specific = STRtree([p for p,kind in spaces.areas if kind != "NeighborhoodLawn"])
    hardscape = STRtree([p for p,kind in spaces.areas
                         if kind in ("PlayGravel","CourtSurface","ParkingSurface","SportsTurf")])
    staged_trees = defaultdict(list)
    counts = defaultdict(int)
    reserved = defaultdict(list)

    def surface(kind, geometry, lift):
        for part in polygons(geometry):
            if part.area < (.025 if kind == "Paint" else 3):
                continue
            x0,z0,x1,z1 = part.bounds
            for tx in range(max(bounds[0],math.floor(x0/tile_size)),min(bounds[2],math.ceil(x1/tile_size))):
                for tz in range(max(bounds[1],math.floor(z0/tile_size)),min(bounds[3],math.ceil(z1/tile_size))):
                    cell = box(tx*tile_size,tz*tile_size,(tx+1)*tile_size,(tz+1)*tile_size)
                    drape((tx,tz),kind,part.intersection(cell),lambda p: lift)

    def plant(at, height):
        x,z = at
        point = Point(x,z)
        if (tree_index.query(point,predicate="dwithin",distance=3.9).size
                or hardscape.query(point,predicate="dwithin",distance=.65).size):
            return
        tile = key(x,z)
        if not (bounds[0] <= tile[0] < bounds[2] and bounds[1] <= tile[1] < bounds[3]):
            return
        staged_trees[tile].append([round(x,2),round(float(elevation(x,z)),3),round(z,2),height])

    def open_ground(geometry):
        geometry = clearance(buildings,geometry,.45)
        geometry = clearance(roads_index,geometry,.19)
        return clearance(protected,geometry,.15)

    for footprint, kind in spaces.areas:
        open_area = open_ground(footprint)
        if kind == "NeighborhoodLawn":
            open_area = clearance(specific, open_area)
        if open_area.area < 12:
            continue
        counts[kind] += 1
        surface(kind,open_area,.046 if kind == "NeighborhoodLawn" else .089)
        for part in polygons(open_area):
            if part.area < 26:
                continue
            axes = frame(part)
            if axes is None:
                continue
            center,u,n,length,width = axes
            if kind == "ParkingSurface" and width > 9:
                # Line only the edge row so circulation and mapped roads stay clear.
                offset = min(width*.29,width*.5-3.15)
                for step in np.arange(-length*.43,length*.45,2.62)[:32]:
                    slit = rectangle(center+u*step+n*offset,u,n,.085,4.55)
                    if part.buffer(-.34).covers(slit):
                        surface("Paint",slit,.116)
            elif kind == "CourtSurface" and width > 8:
                play = rectangle(center,u,n,length*.85,width*.79)
                if part.buffer(-.45).covers(play):
                    surface("Paint",play.boundary.buffer(.047,cap_style=2),.116)
                    surface("Paint",rectangle(center,u,n,.094,width*.79),.116)
            elif kind == "PlayGravel" and width > 6:
                play = rectangle(center,u,n,4.5,3.8)
                if part.buffer(.01).covers(play):
                    tile = key(*center)
                    baseline = min(float(elevation(*(center+u*d+n*.9))) for d in (-1.6,1.6))
                    top = max(float(elevation(*(center+u*d))) for d in (-1.6,1.6))+2.1
                    for distance in (-1.6,1.6):
                        for lateral in (-.85,.85):
                            post = center+u*distance+n*lateral
                            details.tower(tile,"PlaySteel",post,[(min(baseline,float(elevation(*post)))-.12,.066),(top,.066)],7)
                    a,b = center-u*1.72+n*.88,center+u*1.72+n*.88
                    details.slab(tile,"PlaySteel",a,b,top-.055,top+.055,1.76)
                    for distance in (-.69,.69):
                        p = center+u*distance
                        seat = float(elevation(*p))+.48
                        details.slab(tile,"DarkWood",p-u*.23+n*.175,p+u*.23+n*.175,seat,seat+.068,.35)
                        for side in (-1,1):
                            rope = p+u*side*.17
                            details.tower(tile,"StreetIron",rope,[(seat+.055,.017),(top-.035,.017)],5)
            elif kind in ("GardenGround","NeighborhoodLawn") and part.area > 120:
                x0,z0,x1,z1 = part.bounds
                rows = np.arange(z0+3,z1-2,8.4 if kind == "GardenGround" else 12.0)
                for row,z in enumerate(rows):
                    for x in np.arange(x0+3+(row%2)*3.5,x1-2,8.4 if kind == "GardenGround" else 12.0):
                        p = Point(x,z)
                        if part.contains(p) and part.boundary.distance(p) > 3.5:
                            plant((x,z),4.7 if kind=="GardenGround" else 7.2)

    # Private lots are intentionally inferred only beside mapped homes and
    # away from mapped public uses. A gap alone never gets a building.
    residential = box(-9200,-4650,4350,4650)
    garden_exclusions = STRtree([*specific.geometries, *parks.geometries])
    for footprint,tags in features:
        if (tags.get("building") not in ("yes","house","detached","semidetached_house","terrace","residential")
                or not 44 <= footprint.area <= 235 or "historic" in tags or "building:part" in tags
                or not residential.intersects(footprint)):
            continue
        axes = frame(footprint)
        if axes is None:
            continue
        center,u,n,length,width = axes
        seed = abs(round(center[0]*193+center[1]*313))
        if seed % 5 >= 3:
            continue
        front = walks_index.geometries[walks_index.nearest(Point(*center))]
        ref = np.asarray(front.interpolate(front.project(Point(*center))).coords[0])
        if not 3.8 < np.linalg.norm(ref-center) < 37:
            continue
        rear = n if (ref-center) @ n < 0 else -n
        for direction, longitudinal, setback in ((rear,u,width/2),(-rear,u,width/2),(u,n,length/2),(-u,n,length/2)):
            if direction @ (ref-center) > 1.1:
                continue
            pos = center+direction*(setback+4.3)
            garden = rectangle(pos,longitudinal,direction,min(16,max(8,length+1.8)),8.0)
            if garden_exclusions.query(garden,predicate="intersects").size:
                continue
            area = open_ground(garden)
            if area.area < garden.area*.72 or np.ptp(elevation(*np.asarray(garden.exterior.coords).T)) > 4:
                continue
            plot = max(polygons(area),key=lambda p:p.area)
            if plot.area < garden.area*.65:
                continue
            tx,tz = key(*pos)
            neighbors = (other for dx in (-1,0,1) for dz in (-1,0,1)
                         for other in reserved.get((tx+dx,tz+dz),()))
            if any(plot.intersects(other) for other in neighbors):
                continue
            reserved[tx,tz].append(plot)
            counts["Yards"] += 1
            surface("YardGround",plot,.063)
            if seed%4 == 0:
                tree = pos+longitudinal*1.5
                if plot.covers(Point(*tree)):
                    plant(tree,round(3.8+seed%12*.18,2))
            break

    index = {}
    for tile,data in sorted(context["chunks"].items()):
        label = f"{tile[0]}_{tile[1]}"
        context["save_glb"](output/f"{label}.glb",data)
        index[label] = staged_trees.pop(tile,[])
    for tile,rows in sorted(staged_trees.items()):
        index[f"{tile[0]}_{tile[1]}"] = rows
    (output.parent/"neighborhoods.json").write_text(json.dumps(index,separators=(",",":")))
    print("Neighborhoods:",dict(counts),"; tiles:",len(index),flush=True)

