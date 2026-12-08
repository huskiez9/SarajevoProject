"""Build metric Godot terrain and vector features from an OSM PBF and DEM."""
import argparse
import collections
import json
import math
import struct
from functools import lru_cache
from pathlib import Path

import mapbox_earcut
import numpy as np
import osmium
import details
import rivers
import street_fronts
import building_trim
from understory import Understory
import rasterio
from pyproj import Transformer
from shapely import contains_xy, make_valid, intersects_xy
from shapely.geometry import LineString, Point, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import linemerge, unary_union
from shapely.strtree import STRtree

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("source_data", type=Path, help="Directory containing the cached OSM data, DEM and route inputs")
parser.add_argument("output_city", type=Path, help="Destination for generated districts and metadata")
modes = parser.add_mutually_exclusive_group()
modes.add_argument("--architecture-only", action="store_true",
                   help="Generate architectural trim on the existing building models")
modes.add_argument("--facades-only", action="store_true",
                   help="Generate the physical street-front details for long buildings")
modes.add_argument("--neighborhoods-only", action="store_true",
                    help="Generate optional mapped open spaces and residential yards")
parser.add_argument("--architecture-tile", action="append", default=[], metavar="X,Z",
                    help="Limit architectural trim output to one or more district tiles")
args = parser.parse_args()
if args.architecture_tile and not args.architecture_only:
    parser.error("--architecture-tile requires --architecture-only")
try:
    architecture_tiles = {tuple(map(int, tile.split(","))) for tile in args.architecture_tile}
    if any(len(tile) != 2 for tile in architecture_tiles):
        raise ValueError
except ValueError:
    parser.error("each --architecture-tile must be an integer X,Z pair")
WORK = args.source_data
OUTPUT = args.output_city / ("architecture" if args.architecture_only
                             else "frontages" if args.facades_only else "districts")
if not args.neighborhoods_only:
    OUTPUT.mkdir(parents=True, exist_ok=True)
TILE, GRID = 1024, 16
# WGS 84 / UTM zone 34N coordinates anchor a metric, north-up world.
project = Transformer.from_crs(4326, 32634, always_xy=True)
unproject = Transformer.from_crs(32634, 4326, always_xy=True)
east, north = project.transform(18.4295, 43.8582)
bounds = (-15, -9, 9, 9)
extent = box(bounds[0]*TILE, bounds[1]*TILE, bounds[2]*TILE, bounds[3]*TILE)
selection = extent.buffer(120)

def local(lon, lat):
    x, y = project.transform(lon, lat)
    return x-east, north-y

highways = {
    "motorway": 14, "motorway_link": 7, "trunk": 12, "trunk_link": 6,
    "primary": 8, "primary_link": 6, "secondary": 7, "secondary_link": 6,
    "tertiary": 6, "tertiary_link": 5, "unclassified": 5, "residential": 5,
    "living_street": 4, "service": 4, "pedestrian": 4, "footway": 1.7,
    "cycleway": 2.1, "path": 1.5, "track": 2.6, "steps": 1.6,
}
major = {"motorway", "trunk", "primary", "secondary", "tertiary"}
footways = {"footway", "pedestrian", "cycleway", "steps"}
landmark_points = []
tree_points = []
crossings = []
roads = []
features = []

def add_area(shell, holes, tags):
    if len(shell) < 3:
        return
    polygon = Polygon(shell, [ring for ring in holes if len(ring) >= 3])
    if not polygon.is_valid:
        polygon = make_valid(polygon)
    if not selection.intersects(polygon):
        return
    if polygon.geom_type == "Polygon":
        if polygon.area >= 2:
            features.append((orient(polygon, sign=1), tags))
    elif polygon.geom_type in ("MultiPolygon", "GeometryCollection"):
        for part in polygon.geoms:
            if part.geom_type == "Polygon" and part.area >= 2:
                features.append((orient(part, sign=1), tags))

def get_coords(nodes):
    coordinates = [(n.lon, n.lat) for n in nodes if n.location.valid()]
    if not coordinates:
        return []
    lon,lat = zip(*coordinates)
    if max(lon)<18.21 or min(lon)>18.57 or max(lat)<43.77 or min(lat)>43.95:
        return []
    x,y = project.transform(np.asarray(lon),np.asarray(lat))
    return list(zip(x-east,north-y))

class Reader(osmium.SimpleHandler):
    def node(self, node):
        tags = node.tags
        is_crossing = tags.get("highway") == "crossing" and tags.get("crossing:markings", tags.get("crossing")) not in (None, "no", "unmarked")
        if not is_crossing and tags.get("natural") != "tree" and not tags.get("historic"):
            return
        if not node.location.valid():
            return
        location = Point(*local(node.lon, node.lat))
        if not extent.covers(location):
            return
        if is_crossing:
            crossings.append(location)
        if tags.get("natural") == "tree":
            tree_points.append((location.x, location.y, tags.get("height")))
        if tags.get("historic") and tags.get("name"):
            landmark_points.append((location, tags["name"], tags["historic"]))

    def way(self, way):
        tags = way.tags
        highway = tags.get("highway")
        if highway not in highways or tags.get("area") == "yes" or tags.get("tunnel") not in (None, "no"):
            return
        coords = get_coords(way.nodes)
        if len(coords) >= 2:
            line = LineString(coords)
            if line.length > 1 and selection.intersects(line):
                roads.append((line, dict(tags)))

    def area(self, area):
        tags = area.tags
        if not (tags.get("building") or tags.get("building:part") or tags.get("historic")
                or tags.get("natural") in {"wood", "water", "scrub"}
                or tags.get("landuse") in {"forest", "grass", "recreation_ground"}
                or tags.get("leisure") in {"park", "garden"}
                or tags.get("waterway") == "riverbank"
                or (tags.get("area") == "yes" and tags.get("highway") in footways)):
            return
        values = dict(tags)
        for outer in area.outer_rings():
            add_area(get_coords(outer), [get_coords(ring) for ring in area.inner_rings(outer)], values)

print("Reading OSM", flush=True)
# Persist the clipped data so shader/geometry changes never require a second PBF scan.
import pickle
cache = WORK / "osm-build" / "features_fast.pkl"
if cache.exists():
    roads, features, landmark_points, tree_points, crossings = pickle.loads(cache.read_bytes())
else:
    Reader().apply_file(str(WORK / "bosnia-clean.pbf"), locations=True, idx="flex_mem",
        filters=[osmium.filter.KeyFilter("highway","natural","historic","building","building:part","landuse","leisure","waterway","type")])

print(len(roads), "roads;", len(features), "areas;", len(tree_points), "mapped trees", flush=True)

with rasterio.open(WORK / "sarajevo-dem.tif") as raster:
    xs = np.arange(bounds[0]*TILE, bounds[2]*TILE+1, GRID)
    zs = np.arange(bounds[1]*TILE, bounds[3]*TILE+1, GRID)
    xx, zz = np.meshgrid(xs, zs)
    lon, lat = unproject.transform(xx + east, north - zz)
    col, row = (~raster.transform) * (lon, lat)
    col -= 0.5
    row -= 0.5
    ic, ir = np.floor(col).astype(int), np.floor(row).astype(int)
    fx, fz = col-ic, row-ir
    x0, y0, x1, y1 = ic.min(), ir.min(), ic.max()+2, ir.max()+2
    dem = raster.read(1, window=rasterio.windows.Window(x0,y0,x1-x0,y1-y0))
    ic -= x0
    ir -= y0
    elevations = (dem[ir, ic]*(1-fx)*(1-fz) + dem[ir, ic+1]*fx*(1-fz)
                  + dem[ir+1, ic]*(1-fx)*fz + dem[ir+1, ic+1]*fx*fz) - 500.0
# Suppress isolated DSM bumps from roof and canopy returns while preserving hills.
smooth = elevations.copy()
neighbors = [elevations[1:-1,1:-1], elevations[:-2,1:-1], elevations[2:,1:-1],
             elevations[1:-1,:-2], elevations[1:-1,2:]]
median = np.median(neighbors, axis=0)
smooth[1:-1,1:-1] = median * .65 + np.mean(neighbors, axis=0) * .35
elevations = smooth

# OSM way 23480870 is a square as well as a park. Keep the surrounding
# streets on the existing DEM, and soften the DSM dips inside the plaza.
civic_square = next((p for p, tags in features if tags.get("wikidata") == "Q57080514"), Polygon())
if not civic_square.is_empty:
    center = np.asarray(civic_square.centroid.coords[0])
    delta_x, delta_z = xx-center[0], zz-center[1]
    radius = np.hypot(delta_x/36, delta_z/39)
    edge = (radius > .78) & (radius < 1.28)
    design = np.column_stack((delta_x[edge], delta_z[edge], np.ones(edge.sum())))
    sx, sz, level = np.linalg.lstsq(design, elevations[edge], rcond=None)[0]
    plaza_grade = delta_x*np.clip(sx,-.045,.045) + delta_z*np.clip(sz,-.045,.045) + level
    blend = np.clip((1.29-radius)/.57, 0, 1)
    elevations += (plaza_grade-elevations) * blend**2 * (3-2*blend)

def elevation(x, z):
    gx = np.clip((x-xs[0])/GRID, 0, len(xs)-1.0001)
    gz = np.clip((z-zs[0])/GRID, 0, len(zs)-1.0001)
    i, j = np.asarray(gx, dtype=int), np.asarray(gz, dtype=int)
    u, v = gx-i, gz-j
    a, b, c, d = elevations[j,i], elevations[j,i+1], elevations[j+1,i], elevations[j+1,i+1]
    return np.where(u+v <= 1, a+(b-a)*u+(c-a)*v, d+(c-d)*(1-u)+(b-d)*(1-v))

def num(value, fallback):
    try:
        text = str(value).split(";")[0].strip().lower()
        return float(text[:-3]) * .3048 if text.endswith(" ft") else float(text.removesuffix("m").strip())
    except ValueError:
        return fallback

chunks = collections.defaultdict(lambda: collections.defaultdict(list))
def key(x, z):
    return math.floor(x/TILE), math.floor(z/TILE)

def add(tile, material, positions, uvs=None):
    if not (bounds[0] <= tile[0] < bounds[2] and bounds[1] <= tile[1] < bounds[3]):
        return
    chunks[tile][material].append((np.asarray(positions, dtype=np.float32).reshape(-1,3),
                                   None if uvs is None else np.asarray(uvs, dtype=np.float32).reshape(-1,2)))

def triangulate(poly):
    rings = [np.asarray(ring.coords)[:-1] for ring in (poly.exterior, *poly.interiors)]
    coords = np.concatenate(rings)
    indices = mapbox_earcut.triangulate_float64(coords, np.cumsum([len(ring) for ring in rings], dtype=np.uint32)).reshape(-1,3)
    return coords, indices

@lru_cache(maxsize=4096)
def terrain_cell(x, z):
    a, b, c, d = (x, z), (x+GRID, z), (x, z+GRID), (x+GRID, z+GRID)
    return Polygon((a,b,c)), Polygon((d,c,b))

def polygons(geometry):
    if geometry.geom_type == "Polygon":
        if geometry.area > 1e-7:
            yield geometry
    elif hasattr(geometry, "geoms"):
        for part in geometry.geoms:
            yield from polygons(part)

def drape(tile, material, footprint, lift, *, foundation=False):
    """Split surface overlays along the terrain's height breaks."""
    if footprint.is_empty or footprint.area < 1e-7:
        return
    x0, z0, x1, z1 = footprint.bounds
    for x in range(math.floor(x0/GRID)*GRID, math.ceil(x1/GRID)*GRID, GRID):
        for z in range(math.floor(z0/GRID)*GRID, math.ceil(z1/GRID)*GRID, GRID):
            for facet in terrain_cell(x, z):
                for part in polygons(footprint.intersection(facet)):
                    coords, indices = triangulate(part)
                    ground = elevation(*coords.T)
                    offset = lift(coords)
                    top_mesh(tile, material, coords, indices, ground+offset)
                    if foundation and np.max(offset) > .24:
                        top_mesh(tile,"Concrete",coords,indices,ground-.10,underside=True)
                        oriented = orient(part)
                        for ring in (oriented.exterior, *oriented.interiors):
                            rim = np.asarray(ring.coords)[:-1]
                            grade = elevation(*rim.T)
                            low = np.column_stack((rim[:,0],grade-.10,rim[:,1]))
                            high = np.column_stack((rim[:,0],grade+lift(rim),rim[:,1]))
                            next_low = np.roll(low,-1,axis=0)
                            next_high = np.roll(high,-1,axis=0)
                            add(tile,"Concrete",np.stack((low,high,next_low,next_low,high,next_high),axis=1))

def top_mesh(tile, material, coords, indices, height, *, underside=False):
    points = np.column_stack((coords[:,0], np.broadcast_to(height,len(coords)), coords[:,1]))
    faces = points[indices]
    down = np.cross(faces[:,1]-faces[:,0], faces[:,2]-faces[:,0])[:,1] < 0
    flip = ~down if underside else down
    faces[flip] = faces[flip][:, [0,2,1]]
    add(tile, material, faces)

def road_geometry(line, tags):
    highway = tags["highway"]
    lanes = num(tags.get("lanes"), 2)
    width = np.clip(num(tags.get("width"), max(highways[highway], lanes*2.8)
                       if highway in major else highways[highway]), 1, 36)
    half = width * .5
    bridge = tags.get("bridge") not in (None, "no")
    centers = np.asarray(line.coords)
    run = np.r_[0.0, np.linalg.norm(np.diff(centers, axis=0), axis=1).cumsum()]
    dist = np.unique(np.r_[run, np.linspace(0, line.length,
                              max(2, math.ceil(line.length/(1.0 if bridge else 7))+1))])
    coords = np.column_stack([np.interp(dist, run, centers[:,axis]) for axis in range(2)])
    tangent = np.gradient(coords, axis=0)
    length = np.linalg.norm(tangent, axis=1)
    tangent[length <= 1e-7] = [1,0]
    tangent /= np.linalg.norm(tangent, axis=1)[:,None]
    perpendicular = tangent[:,[1,0]] * [-1,1]
    sidewalk = tags.get("sidewalk", "")
    default_walk = highway in {"primary","secondary","tertiary","residential"} and not bridge
    left = (sidewalk in ("both","left","yes") or (not sidewalk and default_walk)
            ) and tags.get("sidewalk:left") not in ("no","separate")
    right = (sidewalk in ("both","right","yes") or (not sidewalk and default_walk)
             ) and tags.get("sidewalk:right") not in ("no","separate")
    walk_width = 1.65 if highway in major else 1.35
    return bridge, lanes, half, left, right, walk_width, dist, coords, perpendicular

def save_glb(path, surface_data):
    blob = bytearray()
    views, accessors, materials, primitives = [], [], [], []
    def accessor(array, kind, component, target, bounds=False):
        blob.extend(bytes(-len(blob)%4))
        views.append(dict(buffer=0,byteOffset=len(blob),byteLength=array.nbytes,target=target))
        blob.extend(array.tobytes())
        item=dict(bufferView=len(views)-1,componentType=component,count=len(array),type=kind)
        if bounds:
            item.update(min=array.min(axis=0).tolist(),max=array.max(axis=0).tolist())
        accessors.append(item)
        return len(accessors)-1
    for name, pieces in surface_data.items():
        positions=np.concatenate([p for p,_ in pieces]).reshape(-1,3,3)
        if not len(positions):
            continue
        uv=np.concatenate([np.zeros((len(p),2),np.float32) if t is None else t for p,t in pieces])
        # Exact duplicate faces from repeated source footprints have no visible purpose.
        canonical = np.sort(positions.view([("x","<f4"),("y","<f4"),("z","<f4")]).reshape(-1,3),axis=1)
        _, distinct=np.unique(canonical.reshape(-1,3),axis=0,return_index=True) if not canonical.dtype.fields else (
            None,np.unique(canonical.view(np.dtype((np.void,36))).reshape(-1),return_index=True)[1])
        distinct.sort()
        positions=positions[distinct]
        uv=uv.reshape(-1,3,2)[distinct].reshape(-1,2)
        normals=np.cross(positions[:,1]-positions[:,0],positions[:,2]-positions[:,0])
        length=np.linalg.norm(normals,axis=1)
        keep=length>0.000001
        normals=normals[keep]/length[keep,None]
        xyz=positions[keep].reshape(-1,3)
        if not len(xyz):
            continue
        tex=uv.reshape(-1,3,2)[keep].reshape(-1,2)
        vertex_normals=np.repeat(normals,3,axis=0)
        if name in ("Ground","Green"):
            x,z=xyz[:,0],xyz[:,2]
            dx=(elevation(x+6,z)-elevation(x-6,z))/12
            dz=(elevation(x,z+6)-elevation(x,z-6))/12
            vertex_normals=np.column_stack((-dx,np.ones(len(x)),-dz))
            vertex_normals=(vertex_normals/np.linalg.norm(vertex_normals,axis=1)[:,None]).astype(np.float32)
        attributes=np.column_stack((xyz,vertex_normals,tex))
        unique, ids=np.unique(attributes,axis=0,return_inverse=True)
        material=dict(name=name)
        materials.append(material)
        attrs=dict(POSITION=accessor(unique[:,:3].astype("<f4"),"VEC3",5126,34962,True),
                   NORMAL=accessor(unique[:,3:6].astype("<f4"),"VEC3",5126,34962))
        if np.any(unique[:,6:]):
            attrs["TEXCOORD_0"]=accessor(unique[:,6:].astype("<f4"),"VEC2",5126,34962)
        short=len(unique)<65536
        primitives.append(dict(attributes=attrs,
                               indices=accessor(ids.astype("<u2" if short else "<u4"),"SCALAR",5123 if short else 5125,34963),
                               material=len(materials)-1))
    document=dict(asset=dict(version="2.0",copyright="© OpenStreetMap contributors | Modified Copernicus DEM GLO-30"),
                  scene=0,scenes=[dict(nodes=[0])],nodes=[dict(mesh=0,name="District")],
                  meshes=[dict(primitives=primitives)],materials=materials,
                  buffers=[dict(byteLength=len(blob))],bufferViews=views,accessors=accessors)
    encoded=json.dumps(document,separators=(",",":")).encode()
    encoded+=b" "*(-len(encoded)%4)
    blob.extend(bytes(-len(blob)%4))
    path.write_bytes(struct.pack("<4sIIII",b"glTF",2,28+len(encoded)+len(blob),len(encoded),0x4E4F534A)
                     +encoded+struct.pack("<II",len(blob),0x004E4942)+blob)


details.attach(globals())
rivers.prepare(globals(), WORK / "retro-build" / "routes.json")
if args.neighborhoods_only:
    import neighborhoods

    neighborhood_output = args.output_city / "neighborhoods"
    neighborhood_output.mkdir(parents=True, exist_ok=True)
    neighborhoods.bake(globals(), neighborhood_output)
    raise SystemExit(0)

if not (args.facades_only or args.architecture_only):
    rivers.build_water(globals())
roads = [section for line, tags in roads for section in rivers.eastern_track_sections(line, tags)]
def assemble_road_crossing(roads, footprint, component_count, name=None):
    """Use one deck where a bridge has separately mapped sidewalk ways."""
    crossing = [(line, tags) for line, tags in roads
                if tags.get("bridge") not in (None,"no") and footprint.covers(line)]
    footpaths = [line for line, tags in crossing if tags["highway"] == "footway"]
    if len(crossing) != component_count or len(footpaths) != 2:
        return roads
    left, right = [np.asarray(sorted((line.coords[0],line.coords[-1]), key=lambda p:p[1]))
                   for line in footpaths]
    axis = LineString((left+right)*.5)
    across = np.diff(np.asarray(axis.coords),axis=0)[0][[1,0]]*[1,-1]
    deck_width = abs((right-left) @ (across/np.linalg.norm(across))).mean()
    replaced = {id(line) for line, _ in crossing}
    tags = dict(highway="secondary",bridge="yes",sidewalk="both",
                surface="asphalt",width=str(deck_width-1.5))
    if name:
        tags["name"] = name
    return [(line, tags) for line, tags in roads if id(line) not in replaced] + [(axis,tags)]

# This way runs along the Bezistan frontage at street level. The
# bridge tag describes an elevated passage locally, with no open span.
bezistan_passage = box(-130,-60,-125,-22)
roads = [(line, {k:v for k,v in tags.items() if k not in ("bridge","layer")})
         if tags.get("bridge") not in (None,"no") and bezistan_passage.covers(line)
         else (line,tags) for line,tags in roads]
roads = assemble_road_crossing(roads,box(-1340,183,-1296,238),6)
roads = assemble_road_crossing(roads,box(-1873,466,-1852,508),3,"Vrbanja")
# Novi most carries one deck and sidewalks. OSM's separate crossing
# ways describe pedestrian routing across that deck, not an upper bridge.
novi_walks = box(268.3,-45.4,282.5,-38.5)
connected_roads = []
for line, tags in roads:
    if (tags.get("bridge") not in (None,"no") and tags["highway"] == "footway"
            and tags.get("footway") in ("crossing","sidewalk") and novi_walks.covers(line)):
        continue
    if tags.get("name") == "Novi most" and line.intersects(box(270,-50,290,-10)):
        tags = dict(tags, sidewalk="both", width="6.1")
    connected_roads.append((line,tags))
roads = connected_roads

# OSM splits bridges at crossings, lane changes and administrative nodes.
# Assemble contiguous segments before computing the vertical profile.
bridge_groups = collections.defaultdict(list)
ordinary_roads = []
bridge_keys = ("highway", "layer", "name", "oneway", "width",
               "sidewalk", "sidewalk:left", "sidewalk:right", "surface")
for line, tags in roads:
    if tags.get("bridge") in (None, "no"):
        ordinary_roads.append((line, tags))
    else:
        bridge_groups[tuple(tags.get(field) for field in bridge_keys)].append((line, tags))
roads = ordinary_roads
for group in bridge_groups.values():
    if len(group) == 1:
        roads.extend(group)
        continue
    merged = linemerge([line for line, _ in group], directed=True)
    segments = STRtree([line for line, _ in group])
    for line in getattr(merged, "geoms", [merged]):
        joined = (group[i][1] for i in segments.query(line, predicate="covers"))
        tags = max(joined, key=lambda tags: num(tags.get("lanes"), 0), default=group[0][1])
        roads.append((line, tags))
roads = [(rivers.bridge_landings(line), tags) if tags.get("bridge") not in (None,"no")
         else (line, tags) for line, tags in roads]
if not (args.facades_only or args.architecture_only):
    (OUTPUT.parent/"river_flows.json").write_text(json.dumps(rivers.row_data,separators=(",",":")))

buildings = [(p,t) for p,t in features if t.get("building", t.get("building:part", "no")) != "no"]
hall = next(p for p,t in buildings if t.get("name")=="Vijećnica")
sebilj = Point(143.43,-164.18).buffer(4.1)
mosques = [p for p,t in buildings if t.get("name") in ("Gazi Husrev-begova džamija","Baščaršijska džamija","Careva džamija","Katedrala Srca Isusova","Brusa Bezistan","Stara pravoslavna crkva")]
saborna_name = "Saborna crkva u Sarajevu"
saborna = next((p for p,t in buildings if t.get("name") == saborna_name), Polygon())

def managed_landmark_part(geometry,tags):
    if not tags.get("building:part") or tags.get("name") == saborna_name:
        return False
    return (geometry.intersection(saborna).area > geometry.area*.63
            or geometry.intersection(hall).area > geometry.area*.60 or sebilj.covers(geometry.representative_point())
            or any(mosque.buffer(.8).intersection(geometry).area > geometry.area*.65 for mosque in mosques))
def clear_channel_building(plan):
    if not rivers.channel_polygon.intersects(plan):
        return plan
    dry = plan.difference(rivers.channel_polygon)
    # Some bridge structures and remnants are mapped as buildings.
    # Never extrude a generic facade and windows into the channel.
    return dry if dry.area >= plan.area * .55 else Polygon()

stadium_centers = [Point(-1626,-1779),Point(-3429,1181)]
def replaced_stand(plan,tags):
    return tags.get("building") in ("grandstand","roof") and any(
        plan.distance(center)<105 for center in stadium_centers)
buildings = [(part, tags) for plan, tags in buildings if not managed_landmark_part(plan, tags) and not replaced_stand(plan,tags)
             for part in polygons(clear_channel_building(plan))]
combined = [p for p,t in buildings if "building" in t]
details.large_plots=[p for p,t in buildings if "building:part" not in t]
details.large_neighbors=STRtree(details.large_plots)
building_tree = STRtree(combined)
# Index genuine elevated parts against their mapped hosts.
host_tags = {id(plan): tags for plan, tags in buildings}
hosts = {}
for plan, tags in buildings:
    if not tags.get("building:part"):
        continue
    overlaps = building_tree.query(plan, predicate="intersects")
    containing = [combined[i] for i in overlaps if combined[i].area > plan.area*.92
                  and combined[i].intersection(plan).area > plan.area*.85]
    if containing:
        hosts[id(plan)] = min(containing, key=lambda footprint: footprint.area)
details.frontage = STRtree([line for line, tags in roads if tags["highway"] in
                            ("footway", "pedestrian", "residential", "service", "living_street",
                             "secondary", "tertiary", "primary")])
details.street_context(roads)
details.civic_square = civic_square
historic_names = {}
for point, name, category in landmark_points:
    for idx in building_tree.query(point, predicate="dwithin", distance=2):
        historic_names[id(combined[idx])] = (name, category)
landmarks = []
historic_seen = set()
def record_landmark(name, category, x, z, height):
    if not name or name in historic_seen:
        return
    historic_seen.add(name)
    landmarks.append([name, category, round(x,2), round(float(height),2), round(z,2)])

print("Building footprints, roofs and landmark records", flush=True)
architecture_count = 0
large_facade_tiles = {(-2,-1),(-1,-1),(0,-1),(-2,0),(-1,0),(0,0)}
target_tiles = {(x, z) for x in range(bounds[0], bounds[2]) for z in range(bounds[1], bounds[3])}
for poly, tags in buildings:
    center = poly.representative_point()
    x, z = center.x, center.y
    tile = key(x,z)
    if tile not in target_tiles or (architecture_tiles and tile not in architecture_tiles):
        continue
    coords, indices = triangulate(poly)
    if not len(indices):
        continue
    ground = elevation(coords[:,0],coords[:,1])
    typical = np.median(ground)
    lower = np.minimum(ground - 0.20, typical - .3)
    tagged_base = num(tags.get("min_height"), num(tags.get("building:min_level"), 0)*3)
    host = hosts.get(id(poly))
    if tags.get("building:part") == "roof" and tagged_base == 0 and not tags.get("height"):
        continue
    if tagged_base > 0:
        if host is None and tags.get("bridge") in (None, "no"):
            tagged_base = 0
        if tagged_base > 0:
            bottom = typical + tagged_base
            if host is not None:
                parent_height = num(host_tags[id(host)].get("height"), 0)
                if 0 < tagged_base - parent_height <= 4 and parent_height > 0:
                    footprint = np.asarray(host.exterior.coords)[:-1]
                    bottom = np.median(elevation(footprint[:,0],footprint[:,1])) + parent_height - .07
            lower = np.full(len(coords), bottom)
    canopy = (tags.get("building") in ("roof", "carport")
              or tags.get("building:part") == "roof")
    if canopy:
        tagged_base = max(tagged_base, 2.45)
        lower = np.full(len(coords), typical + tagged_base)
    small = poly.area < 32 or tags.get("building") in ("shed","garage","garages","hut")
    seed = abs(round(x * 197) + round(z * 347))
    house = tags.get("building") in ("yes", "house", "residential", "detached",
                                    "semidetached_house", "terrace", "farm")
    default_levels = 1 if small else (2 if poly.area < 220 else 3)
    if house and 32 <= poly.area < 240 and not tags.get("building:part"):
        default_levels = (1, 1, 2, 2, 2, 3)[seed % 6] if poly.area < 135 else (1, 2, 2, 2, 3)[seed % 5]
    levels = num(tags.get("building:levels"), default_levels)
    height = np.clip(num(tags.get("height"), max(2.7, levels*3.05+0.4)), 2.3, 145.0)
    roof_floor = max(typical+height, float(np.max(lower))+1.6)
    if canopy:
        roof_floor = max(typical + tagged_base + .16, typical + num(tags.get("height"), tagged_base + .22))
    heritage_name, heritage_kind = historic_names.get(id(poly), ("", ""))
    historic = tags.get("historic") not in (None,"no") or bool(heritage_name) or bool(tags.get("heritage"))
    worship = tags.get("amenity") == "place_of_worship" or tags.get("building") in ("church","mosque","cathedral","synagogue")
    facade = "Stone" if historic or worship else "Industrial" if tags.get("building") in ("industrial","warehouse","retail","garages") else "Facade"
    if tags.get("building:material") in {"brick","stone"}:
        facade = "Brick" if tags["building:material"] == "brick" else "Stone"
    facade = details.architectural_style(tags,np.array([x,z]),facade)
    if canopy:
        facade = "Concrete"
    elif tags.get("building:part") and (tagged_base > 25 or height - tagged_base < 2.5):
        facade = "Concrete"
    if small and not canopy and not historic and not worship and facade != "Bazaar":
        facade = "Shed"
    if tile in large_facade_tiles:
        facade = details.size_style(poly,tags,height) or facade
    center_blocks = -2080 < x < -104 and -305 < z < 500
    if (not worship and not canopy and not tags.get("building:part")
            and facade in ("Facade","Stone","Brick","Apartment","Commercial","Institution")
            and (details.habsburg_frontage(poly) or (center_blocks and height >= 10.5))):
        facade = "PeriodFacade"
    heritage_style = details.HERITAGE_FACADES.get(tags.get("wikidata"))
    if heritage_style:
        facade, authored_height, _ = heritage_style
        roof_floor = max(typical + authored_height, float(np.max(lower)) + 1.6)
    civic_style = details.CIVIC_FACADES.get(tags.get("wikidata"))
    if civic_style:
        facade, minimum_height = civic_style
        roof_floor = max(roof_floor, typical + minimum_height)
    if args.facades_only:
        street_fronts.build(poly,tags,tile,facade,typical,roof_floor,historic=historic or worship)
        continue
    if not args.architecture_only:
        top_mesh(tile, "Concrete", coords, indices, lower, underside=True)
    style = tags.get("roof:shape")
    roof_material = "TileRoof"
    if house and not historic and not worship:
        roof_material = "TileRoof" if facade == "Bazaar" else ("TileRoof", "TileRoof", "SlateRoof", "WeatheredRoof")[seed % 4]
    if tags.get("name") == saborna_name:
        style, roof_material = "flat", "Lead"
    elif tags.get("name") == "Crkva svetog Josipa":
        style, roof_material = "gabled", "SlateRoof"
    if canopy or civic_style:
        style = "flat"
    if heritage_style:
        style = heritage_style[2]
        if facade == "DespicWall":
            roof_material = "Copper"
        elif facade == "InatWall":
            roof_material = "TileRoof"
    if style is None and not historic and not worship:
        if small:
            style = "skillion" if seed % 3 else "flat"
        elif house and poly.area < 320:
            style = ("gabled", "gabled", "gabled", "skillion", "flat")[seed % 5]
    elif style is None and not small and poly.area < 320 and facade != "Industrial":
        style = "gabled"
    if args.architecture_only:
        height_at = lambda point: roof_floor
        pitched = False
        ridge = None
        if style in ("gabled","hipped","pyramidal") and not poly.interiors and poly.area < 2500:
            rect = np.asarray(poly.minimum_rotated_rectangle.exterior.coords)[:4]
            edges = np.roll(rect,-1,axis=0)-rect
            axis = edges[np.argmax(np.linalg.norm(edges,axis=1))]
            axis /= np.linalg.norm(axis)
            cross = np.array([-axis[1],axis[0]])
            middle = np.asarray(poly.centroid.coords[0])
            span = max(.75,np.ptp((coords-middle) @ cross)*.5)
            peak = np.clip(num(tags.get("roof:height"), span*.42), .65, 5.0)
            height_at = lambda point: roof_floor + peak * np.clip(1-abs((point-middle) @ cross)/span,0,1)
            ridge = (middle, axis)
            pitched = True
        elif style == "skillion":
            rect = np.asarray(poly.minimum_rotated_rectangle.exterior.coords)[:4]
            edges = np.roll(rect,-1,axis=0)-rect
            slope = edges[np.argmin(np.linalg.norm(edges,axis=1))]
            slope /= max(np.linalg.norm(slope), .001)
            slope *= .19 if seed % 2 else -.19
            base_level = np.min(coords @ slope)
            height_at = lambda point: roof_floor + point @ slope - base_level
            pitched = True
        architecture_count += building_trim.build(tile,poly,tags,facade,typical,roof_floor,
            roof_material,height_at,pitched=pitched,ridge=ridge)
        continue
    roof = np.full(len(coords), roof_floor)
    # Add a ridge by splitting the footprint into a pair of projected roof slopes.
    roof_profile = None
    if style in ("gabled","hipped","pyramidal") and not poly.interiors and poly.area < 2500:
        rect = np.asarray(poly.minimum_rotated_rectangle.exterior.coords)[:4]
        sides = np.roll(rect,-1,axis=0)-rect
        axis = sides[np.argmax(np.linalg.norm(sides,axis=1))]
        axis /= np.linalg.norm(axis)
        cross = np.array([-axis[1],axis[0]])
        middle = np.asarray(poly.centroid.coords[0])
        span = max(.75,np.ptp((coords-middle) @ cross)*.5)
        peak = np.clip(num(tags.get("roof:height"), span*.42), .65, 5.0)
        from shapely.ops import split
        run = np.linalg.norm(np.ptp(coords,axis=0)) + 2
        ridge = LineString([middle-axis*run,middle+axis*run])
        for side in split(poly,ridge).geoms:
            points, faces = triangulate(side)
            heights = roof_floor + peak * np.clip(1-abs((points-middle) @ cross)/span,0,1)
            top_mesh(tile,roof_material,points,faces,heights)
        offsets = (coords-middle) @ cross
        roof += peak * np.clip(1-abs(offsets)/span,0,1)
        roof_profile = offsets, peak
    elif style == "skillion":
        rectangle = np.asarray(poly.minimum_rotated_rectangle.exterior.coords)[:4]
        edges = np.roll(rectangle, -1, axis=0) - rectangle
        slope = edges[np.argmin(np.linalg.norm(edges, axis=1))]
        slope /= max(np.linalg.norm(slope), 0.001)
        slope_rise = (coords @ slope) * (0.19 if seed % 2 else -0.19)
        roof += slope_rise - slope_rise.min()
        top_mesh(tile, roof_material, coords, indices, roof)
    else:
        top_mesh(tile,"FlatRoof",coords,indices,roof)
    offset = 0
    for ring in (poly.exterior,*poly.interiors):
        count = len(ring.coords)-1
        a = np.arange(offset,offset+count)
        b = np.roll(a,-1)
        edge_length = np.linalg.norm(coords[b]-coords[a],axis=1)
        # Use complete, wider bays. The phase varies by building and wall
        # while remaining constant across each face.
        width = np.where(edge_length < 1.95, .45, np.maximum(1, np.round(edge_length/3.5))*3.5)
        phase = ((seed + a * 17) % 137) * 3.5
        start0 = np.column_stack((coords[a,0], lower[a], coords[a,1]))
        end0 = np.column_stack((coords[b,0], lower[b], coords[b,1]))
        start1 = np.column_stack((coords[a,0], roof[a], coords[a,1]))
        end1 = np.column_stack((coords[b,0], roof[b], coords[b,1]))
        zero = phase
        width += phase
        low_a, low_b = lower[a]-typical, lower[b]-typical
        top_a, top_b = roof[a]-typical, roof[b]-typical
        def uv(u,v):
            return np.column_stack((u,v))
        faces = np.stack((start0,start1,end0,end0,start1,end1),axis=1)
        tex = np.stack((uv(zero,low_a),uv(zero,top_a),uv(width,low_b),
                        uv(width,low_b),uv(zero,top_a),uv(width,top_b)),axis=1)
        add(tile,facade,faces,tex)
        if roof_profile is not None:
            offsets, peak = roof_profile
            crosses = offsets[a]*offsets[b] < -0.000001
            if np.any(crosses):
                ra, rb = a[crosses], b[crosses]
                weight = offsets[ra]/(offsets[ra]-offsets[rb])
                ridge_points = coords[ra]+(coords[rb]-coords[ra])*weight[:,None]
                ridge_top = np.column_stack((ridge_points[:,0],np.full(len(ra),roof_floor+peak),ridge_points[:,1]))
                filler = np.stack((start1[crosses],ridge_top,end1[crosses]),axis=1)
                filler_uv = np.stack((uv(zero[crosses],top_a[crosses]),
                                      uv(zero[crosses]+(width[crosses]-zero[crosses])*weight,np.full(len(ra),roof_floor+peak-typical)),
                                      uv(width[crosses],top_b[crosses])),axis=1)
                add(tile,facade,filler,filler_uv)
        offset += count
    if canopy and host is None:
        for support in np.asarray(poly.minimum_rotated_rectangle.exterior.coords)[:4]:
            position = support*.84 + np.array([x,z])*.16
            grade = elevation(*position)
            details.tower(tile, "Metal", position,
                          [(grade-.2,.105),(typical+tagged_base,.105)],6)
    if not canopy and (not tags.get("building:part") or tags.get("name") == saborna_name):
        details.detail_building(poly,tags,tile,facade,typical,roof_floor,
                                central_frontage=tile in large_facade_tiles)
    if historic or worship or civic_style or heritage_style:
        record_landmark(tags.get("name",heritage_name), tags.get("historic",heritage_kind or "place_of_worship"),
                        x,z,elevation(x,z)+2.4)
if args.facades_only or args.architecture_only:
    for (x, z), materials in sorted(chunks.items()):
        if materials:
            save_glb(OUTPUT/f"{x}_{z}.glb", materials)
    tiles_written = sum(bool(materials) for materials in chunks.values())
    print(f"Wrote {tiles_written} {OUTPUT.name} tiles", flush=True)
    if args.architecture_only:
        print(f"Architectural detail evaluated for {architecture_count} buildings", flush=True)
    raise SystemExit(0)
for point, name, category in landmark_points:
    record_landmark(name,category,point.x,point.y,elevation(point.x,point.y)+2.4)

details.stadium_terraces()
details.street_furniture(roads, buildings, features, rivers.channel_polygon, WORK / "ottoman" / "zones.json")
print("Building walk surfaces and bridge decks", flush=True)
road_obstacles = []
marked_roads = []
bridge_landings = []
bridge_surfaces = {}
for line, tags in roads:
    if tags.get("bridge") in (None, "no") or not extent.intersects(line):
        continue
    geometry = road_geometry(line, tags)
    _, _, half, left, right, walk_width, dist, coords, normal = geometry
    ground = elevation(*coords.T)
    deck = rivers.deck_height(coords, dist/line.length, ground, tags.get("name",""),
                              normal, half+walk_width*left, half+walk_width*right)
    bridge_surfaces[id(line)] = geometry, deck
    if rivers.channel_polygon.intersects(line.buffer(half+walk_width, quad_segs=1)):
        for j in (0, -1):
            edges = coords[j] + normal[j]*np.array([[-half-walk_width*left],
                                                   [half+walk_width*right]])
            landing = LineString(edges)
            bridge_landings.append((landing, deck[j] + .085))
landing_index = STRtree([landing for landing, _ in bridge_landings])
for line,tags in roads:
    if not extent.intersects(line):
        continue
    highway = tags["highway"]
    if id(line) in bridge_surfaces:
        geometry, center_y = bridge_surfaces[id(line)]
    else:
        geometry = road_geometry(line, tags)
        center_y = None
    bridge, lanes, half, left, right, walk_width, dist, coords, perpendicular = geometry
    tag = tags.get("surface","")
    paving = tag in ("paving_stones","sett","cobblestone","unhewn_cobblestone")
    dirt = tag in ("dirt","ground","gravel","fine_gravel","unpaved","compacted","grass") or (highway in ("track","path") and not tag)
    material = "Setts" if paving else "Path" if dirt else "Pavers" if highway in footways and highway != "cycleway" else "Asphalt"
    road_obstacles.append(line.buffer(half + (1.8 if left or right else .6), quad_segs=2))
    nearby_landings = [] if bridge else landing_index.query(line, predicate="dwithin", distance=22)
    near_water = not bridge and rivers.channel_polygon.intersects(line.buffer(half+walk_width, quad_segs=1))
    def lift(points, offset_h):
        approach = np.zeros(len(points))
        for i in nearby_landings:
            landing, grade = bridge_landings[i]
            start, end = np.asarray(landing.coords)
            edge = end-start
            t = np.clip(((points-start) @ edge) / (edge @ edge), 0, 1)
            d = np.linalg.norm(points - (start + t[:, None]*edge), axis=1)
            f = np.clip(1-d/16.0,0,1)
            rise = grade - elevation(*points.T)
            approach = np.maximum(approach,rise*f*f*(3-2*f))
        return offset_h + approach

    def strip(start,end,m,offset_h,crosswalk=False):
        edge_a = coords + perpendicular*start
        edge_b = coords + perpendicular*end
        if not bridge:
            for i in range(len(coords)-1):
                if crosswalk and not (dist[i] > 3 and dist[i+1] < line.length-3 and dist[i]%8 < 3.7):
                    continue
                outline = Polygon((edge_a[i], edge_a[i+1], edge_b[i+1], edge_b[i]))
                if not outline.is_valid:
                    outline = make_valid(outline)
                if near_water:
                    outline = outline.difference(rivers.channel_polygon)
                if not civic_square.is_empty and outline.intersects(civic_square):
                    outline = outline.difference(civic_square)
                drape(key(*((coords[i]+coords[i+1])*.5)), m, outline,
                      lambda points: lift(points, offset_h),
                      foundation=len(nearby_landings)>0 and m!="Paint")
            return
        a,b = [np.column_stack((edge[:,0], center_y+offset_h, edge[:,1])) for edge in (edge_a, edge_b)]
        faces = np.stack((a[:-1],a[1:],b[:-1],b[:-1],a[1:],b[1:]),axis=1)
        # Flip to ensure glTF-facing-up regardless of signed strip direction.
        normals = np.cross(faces[:,1]-faces[:,0],faces[:,2]-faces[:,0])[:,1]
        flip = normals < 0
        faces[flip] = faces[flip][:,[0,2,1,3,5,4]]
        mids = (coords[:-1]+coords[1:])*.5
        keys = np.floor(mids/TILE).astype(int)
        for tile in np.unique(keys,axis=0):
            mask = np.all(keys==tile,axis=1)
            if crosswalk:
                mask &= (dist[:-1]>3)&(dist[1:]<line.length-3)&(dist[:-1]%8<3.7)
            add(tuple(tile),m,faces[mask])
    offset_h = (.16 if bridge else .09) + (.035 if highway in major else 0)
    if not bridge:
        if highway in footways:
            offset_h = {"Pavers": .055, "Setts": .065, "Path": .075}.get(material,.055)
        elif material != "Asphalt":
            offset_h += .011 if material == "Setts" else .022
    strip(-half,half,"Bridge" if bridge else material,offset_h)
    if not bridge and highway not in footways and material == "Asphalt":
        marked_roads.append((line,half,offset_h))
    for direction, has_walk in ((-1,left),(1,right)):
        if has_walk:
            outer = half + (1.65 if highway in major else 1.35)
            strip(min(direction*half,direction*outer),max(direction*half,direction*outer),"Pavers",offset_h+.105)
    if bridge:
        rivers.build_bridge_shell(globals(), coords, perpendicular, center_y + offset_h,
                                  half, walk_width, left, right, tags.get("name", ""))
        rivers.build_bridge(globals(),line,dist,center_y,half+walk_width*left,
                            half+walk_width*right,tags,offset_h)
    if not bridge and highway in major and lanes >= 2 and material == "Asphalt" and line.length > 16:
        strip(-.060,.060,"Paint",offset_h+.023,True)

street_index = STRtree([line for line,_,_ in marked_roads])
for point in crossings:
    index = street_index.nearest(point)
    if index is None:
        break
    line, half, offset_h = marked_roads[index]
    if (line.distance(point) > 2 or rivers.channel_polygon.intersects(point.buffer(9, quad_segs=2))
            or landing_index.query(point,predicate="dwithin",distance=17).size):
        continue
    along = line.project(point)
    center_point = line.interpolate(along)
    ahead, behind = line.interpolate(along+1.2), line.interpolate(along-1.2)
    direction = np.array([ahead.x-behind.x, ahead.y-behind.y])
    magnitude = np.linalg.norm(direction)
    if magnitude < .1:
        continue
    direction /= magnitude
    tangent = np.array([-direction[1],direction[0]])
    center_point = np.array([center_point.x,center_point.y])
    tile = key(*center_point)
    for step in np.arange(-half+.18, half-.22, .63):
        coords = np.array([center_point + tangent*(step+a) + direction*b
                           for a,b in ((0,-1.05),(.31,-1.05),(.31,1.05),(0,1.05))])
        drape(tile,"Paint",Polygon(coords),lambda points: offset_h+.027)

print("Adding waterways, paved squares, mapped trees and woodland", flush=True)
green = []
if not civic_square.is_empty:
    details.liberation_square(civic_square, features, roads, drape, polygons, TILE)
for poly, tags in features:
    if tags.get("natural") in ("wood","scrub") or tags.get("landuse") in ("forest","grass","recreation_ground") or tags.get("leisure") in ("park","garden"):
        if poly is not civic_square:
            green.append((poly,tags.get("natural") == "wood" or tags.get("landuse") == "forest"))
    water = tags.get("natural") == "water" or tags.get("waterway") == "riverbank"
    plaza = tags.get("area") == "yes" and tags.get("highway") in footways
    if (water and id(poly) not in rivers.handled and tags.get("water")!="fountain") or plaza:
        x0,z0,x1,z1=poly.bounds
        for tx in range(math.floor(x0/TILE),math.floor(x1/TILE)+1):
            for tz in range(math.floor(z0/TILE),math.floor(z1/TILE)+1):
                part = poly.intersection(box(tx*TILE,tz*TILE,(tx+1)*TILE,(tz+1)*TILE))
                parts = [part] if part.geom_type=="Polygon" else list(part.geoms) if hasattr(part,"geoms") else []
                for piece in parts:
                    if piece.geom_type != "Polygon" or piece.area < .25:
                        continue
                    # Segment long narrow polygons so the surface follows the
                    # local slope instead of bridging across terrain samples.
                    from shapely import segmentize
                    if plaza:
                        dry = piece.difference(rivers.channel_polygon).difference(civic_square)
                        drape((tx,tz), "Setts", dry, lambda points: .035)
                    else:
                        pts, indices = triangulate(segmentize(piece, 8))
                        top_mesh((tx,tz), "Water", pts, indices, elevation(*pts.T) + .11)

understory = Understory(combined, road_obstacles, rivers.channel_polygon,
                        [civic_square, *[poly for poly, tags in features if tags.get("leisure") in ("pitch", "stadium")
                         or tags.get("natural") == "water"
                         or (tags.get("area") == "yes" and tags.get("highway") in footways)]])
green_tree = STRtree([poly for poly, _ in green])
# Preserve the vetted tree distribution from the previous city pass.
tree_tiles = WORK / "metric-project" / "city" / "districts"
tree_map = collections.defaultdict(list)
for tree_path in tree_tiles.glob("*.json"):
    tx,tz=map(int,tree_path.stem.split("_"))
    rows = np.asarray(json.loads(tree_path.read_text()), dtype=float)
    if not len(rows):
        continue
    rows = rows[~intersects_xy(rivers.channel_polygon, rows[:,0], rows[:,2])]
    rows[:,1] = elevation(rows[:,0], rows[:,2])
    tree_map[tx,tz] = rows.round(3).tolist()

tiles=[]
print("Writing streamed mesh tiles",flush=True)
for tx in sorted({tx for tx,tz in target_tiles}):
    for tz in [tz for x,tz in target_tiles if x==tx]:
        tile=(tx,tz)
        step=TILE//GRID
        ix,iz=(tx-bounds[0])*step,(tz-bounds[1])*step
        positions=np.stack((xx[iz:iz+step+1,ix:ix+step+1],
                            elevations[iz:iz+step+1,ix:ix+step+1],
                            zz[iz:iz+step+1,ix:ix+step+1]),axis=-1)
        p00,p01,p10,p11=positions[:-1,:-1],positions[:-1,1:],positions[1:,:-1],positions[1:,1:]
        tris=np.stack((p00,p10,p01,p11,p01,p10),axis=2)
        search=box(tx*TILE,tz*TILE,(tx+1)*TILE,(tz+1)*TILE)
        center=(p00+p11)*.5
        mask=np.zeros(center.shape[:2],bool)
        for index in green_tree.query(search,predicate="intersects"):
            mask |= contains_xy(green[index][0],center[:,:,0],center[:,:,2])
        coast=rivers.channel_polygon.intersection(search.buffer(GRID))
        coastline = rivers.channel_polygon.boundary.intersection(search.buffer(GRID))
        coast_alive=not coast.is_empty
        if coast_alive:
            near=intersects_xy(coast.buffer(GRID*.78,quad_segs=2),center[:,:,0],center[:,:,2])
        else:
            near=np.zeros(mask.shape,bool)
        add(tile,"Ground",tris[~mask & ~near])
        add(tile,"Green",tris[mask & ~near])
        for faces,is_green in zip(tris[near],mask[near]):
            for face in faces.reshape(2,3,3):
                footprint = Polygon(face[:,[0,2]])
                cut = footprint.difference(coast)
                pieces=[cut] if cut.geom_type=="Polygon" else list(cut.geoms) if hasattr(cut,"geoms") else []
                for piece in pieces:
                    if piece.geom_type!="Polygon" or piece.area<.0001:
                        continue
                    piece = orient(piece)
                    coords,indices=triangulate(piece)
                    heights = rivers.shore_heights(coords, coastline, elevation)
                    top_mesh(tile,"Green" if is_green else "Ground",coords,indices,heights)
                    rivers.add_shore_wall(tile, piece, coords, heights, coastline, add)
        filename=f"{tx}_{tz}"
        district = chunks.pop(tile)
        understory.scatter(tile, district.get("Green", []))
        save_glb(OUTPUT/f"{filename}.glb",district)
        if tree_map[tile]:
            (OUTPUT/f"{filename}.json").write_text(json.dumps(tree_map[tile],separators=(",",":")))
        tiles.append([tx,tz,bool(tree_map[tile])])

(OUTPUT.parent/"urban_plants.json").write_text(json.dumps(understory.tiles,separators=(",",":")))

# Find a mapped pedestrian path in the historic center that has building clearance.
target=np.array(local(18.4310,43.8592))
candidates=[]
for line,tags in roads:
    if tags["highway"] not in ("footway","pedestrian","living_street","residential"):
        continue
    if line.distance(Point(*target)) > 230:
        continue
    for dist in np.arange(3,line.length-3,3):
        p=line.interpolate(dist)
        point=np.array([p.x,p.y])
        if building_tree.query(p,predicate="dwithin",distance=1.2).size:
            continue
        direction=line.interpolate(dist+2)
        yaw=math.atan2(-(direction.x-p.x),-(direction.y-p.y))
        candidates.append((np.linalg.norm(point-target),p.x,float(elevation(*point))+1.1,p.y,yaw))
_,x,y,z,yaw=min(candidates,default=(0,*[target[0],float(elevation(*target))+2,target[1],0]))
fountain_coords=json.loads((WORK/"osm-build"/"sebilj.json").read_text())
fountain=Polygon([local(lon,lat) for lon,lat in fountain_coords]).centroid
record_landmark("Sebilj","fountain",fountain.x,fountain.y,elevation(fountain.x,fountain.y)+2.4)
max_height = round(float(elevations.max()-elevations.min()),1)
metadata=dict(tile_size=TILE,bounds=bounds,tiles=tiles,landmarks=landmarks,spawn=[x,y,z,yaw],
              counts=dict(buildings=len(buildings),roads=len(roads),mapped_trees=len(tree_points),
                          planted_trees=sum(map(len,tree_map.values()))-len(tree_points),landmarks=len(landmarks),
                          relief_m=max_height))
(OUTPUT.parent/"districts.json").write_text(json.dumps(metadata,separators=(",",":")))
print(metadata["counts"], metadata["spawn"], flush=True)
