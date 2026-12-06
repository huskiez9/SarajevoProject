import collections
import json
import math
from pathlib import Path

import numpy as np
from shapely import contains_xy, dwithin, intersects_xy, make_valid, points, prepare as prepare_geometry, segmentize
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import substring, unary_union
from shapely.strtree import STRtree


def road_clearance(context, channel, location, highway, name="", radius=28):
    """Trim the mapped bank against the paved edge at a known encroachment."""
    neighborhood = Point(*location).buffer(radius)
    strips = []
    for line, tags in context["roads"]:
        if (tags["highway"] != highway or tags.get("name", "") != name
                or tags.get("bridge") not in (None, "no")
                or not line.intersects(neighborhood)):
            continue
        _, _, half, left, right, walk, _, coords, normals = context["road_geometry"](line, tags)
        a = coords - normals * (half + walk * left + .15)
        b = coords + normals * (half + walk * right + .15)
        for i in range(len(coords) - 1):
            strip = Polygon((a[i], a[i+1], b[i+1], b[i]))
            if strip.intersects(neighborhood):
                strips.append(make_valid(strip) if not strip.is_valid else strip)
    return channel.difference(unary_union(strips))


def is_eastern_track(line, tags):
    return (tags["highway"] == "track" and tags.get("bridge") in (None, "no")
            and line.length > 1500 and line.distance(Point(3927, 2132)) < 6)


def eastern_track_bank(channel, roads, centerlines):
    # The riverside track shares the mapped flood-bank polygon upstream.
    # Clear the track margin while preserving a continuous main channel.
    tracks = [line for line, tags in roads if is_eastern_track(line, tags)]
    if not tracks:
        return channel
    axis = unary_union([line for line, group in centerlines if group == "Miljacka"])
    track = unary_union([line.buffer(1.52, cap_style=2) for line in tracks])
    trim = track.difference(axis.buffer(2.25))
    local = track.buffer(32)
    banks = channel.intersection(local).difference(trim)
    pieces = getattr(banks, "geoms", [banks])
    banks = unary_union([part for part in pieces if part.intersects(axis) or part.intersects(local.boundary)])
    return unary_union([channel.difference(local), banks])


def eastern_track_route(line):
    """Follow the dry bank around channel bends where the mapped track is wet."""
    edge = channel_polygon.buffer(1.56, quad_segs=2)
    parts = getattr(edge, "geoms", [edge])
    diversions = []
    for polygon in parts:
        if not polygon.intersects(line):
            continue
        ring = LineString(polygon.exterior.coords)
        wet = polygon.intersection(line)
        for interval in getattr(wet, "geoms", [wet]):
            if interval.geom_type != "LineString" or interval.length < .02:
                continue
            start, end = sorted(line.project(Point(p)) for p in (interval.coords[0], interval.coords[-1]))
            entry, exit = line.interpolate(start), line.interpolate(end)
            if max(entry.distance(ring), exit.distance(ring)) > .005:
                continue
            a, b = ring.project(entry), ring.project(exit)
            direct = substring(ring, a, b)
            if a <= b:
                wrap = list(substring(ring, 0, a).coords)[::-1] + list(substring(ring, b, ring.length).coords)[::-1]
            else:
                wrap = list(substring(ring, a, ring.length).coords) + list(substring(ring, 0, b).coords)
            alternate = LineString(wrap)
            boundary = min((direct, alternate), key=lambda candidate: candidate.length)
            if boundary.length <= (end-start)*1.9+12:
                diversions.append((start, end, list(boundary.coords)))
    if not diversions:
        return line
    route = []
    cursor = 0
    for start, end, coords in sorted(diversions):
        if start < cursor:
            continue
        route.extend(substring(line, cursor, start).coords)
        route.extend(coords)
        cursor = end
    route.extend(substring(line, cursor, line.length).coords)
    # Shared split locations may differ only by projection roundoff.
    clean = [route[0]]
    for point in route[1:]:
        if math.dist(point, clean[-1]) > .001:
            clean.append(point)
    return LineString(clean)


def eastern_track_sections(line, tags):
    if not is_eastern_track(line, tags):
        return [(line, tags)]
    route = eastern_track_route(line)
    wet = route.intersection(channel_polygon)
    spans = []
    for part in getattr(wet, "geoms", [wet]):
        if part.geom_type != "LineString" or part.length < 1:
            continue
        a, b = sorted(route.project(Point(p)) for p in (part.coords[0], part.coords[-1]))
        a, b = max(0, a-5), min(route.length, b+5)
        spans.append((a, b))
    runs = []
    for a, b in sorted(spans):
        if runs and a <= runs[-1][1]:
            runs[-1] = (runs[-1][0], max(b, runs[-1][1]))
        else:
            runs.append((a, b))
    sections = []
    cursor = 0.0
    for a, b in runs:
        if a > cursor:
            sections.append((substring(route, cursor, a), tags))
        sections.append((substring(route, a, b), dict(tags, bridge="yes", width="2.6", sidewalk="no")))
        cursor = b
    if cursor < route.length:
        sections.append((substring(route, cursor, route.length), tags))
    return sections


def prepare(context, routes_path):
    global surface_height, flow_tree, channel_polygon, row_data, handled, segments, routine
    global groups, candidates
    local, features, tile, elevation, roads, extent = [
        context[k] for k in ("local", "features", "TILE", "elevation", "roads", "extent")]
    groups = collections.defaultdict(list)
    centerlines = []
    for route in json.loads(Path(routes_path).read_text()):
        tags=route["tags"]
        name=tags.get("name","")
        line=LineString([local(lon,lat) for lon,lat in route["coords"]])
        if not line.intersects(extent):
            continue
        if name=="Festina Lente" and tags.get("highway") and tags.get("bridge"):
            if not any(t.get("name")==name and way.distance(line)<2 for way,t in roads):
                roads.append((line,tags))
            continue
        if tags.get("waterway") not in ("river","stream"):
            continue
        if name not in ("Miljacka","Bosna","Mala Bosna"):
            roman=Point(*local(18.28610,43.83159))
            if line.distance(roman)>21 or line.length<10:
                continue
        group="Miljacka" if name=="Miljacka" else "Bosna"
        centerlines.append((line,group))
    # The English-named landmark is mapped as a bridge polygon separate
    # from the roads. Derive centerline and deck width from that footprint.
    roman = next(item for item in json.loads(Path(routes_path).read_text()) if item["id"]==1115515654)
    mapped = Polygon([local(lon,lat) for lon,lat in roman["coords"]])
    rectangle=np.array(mapped.minimum_rotated_rectangle.exterior.coords[:4])
    edges=np.roll(rectangle,-1,axis=0)-rectangle
    sizes=np.linalg.norm(edges,axis=1)
    longest=int(np.argmax(sizes))
    across=edges[longest]/sizes[longest]
    center=np.array(mapped.centroid.coords[0])
    half=float(max(sizes))*.494
    bridge_line=LineString([center-across*half,center+across*half])
    roads[:] = [(way,tags) for way,tags in roads if not (
        tags.get("bridge") not in (None,"no") and way.distance(Point(*center))<9.0
        and way.difference(bridge_line.buffer(9.0)).length < way.length*.35)]
    roads.append((bridge_line,dict(
        highway="footway",bridge="yes",historic="yes",surface="sett",
        width=str(float(min(sizes))),name="Rimski most")))

    existing = [(id(p),p,t) for p,t in features if (t.get("natural")=="water" or t.get("waterway")=="riverbank")
                and t.get("water") not in ("pond","reservoir","fountain","lake","basin")]
    existing_index=STRtree([p for _,p,_ in existing])
    sections=[]
    handled=set()
    for line,group in centerlines:
        dist=np.linspace(0,line.length,max(2,int(line.length/5.5)+1))
        pts=np.array([line.interpolate(float(d)).coords[0] for d in dist])
        profile=elevation(pts[:,0],pts[:,1])
        profile=np.array([np.percentile(profile[max(0,i-7):i+8],40) for i in range(len(profile))])
        # OSM traces the waterways downstream. Keep an open, descending
        # water surface and smooth DSM returns from bridges and tree cover.
        if profile[0]<profile[-1]:
            pts=pts[::-1].copy()
            profile=profile[::-1].copy()
        if group=="Bosna":
            profile -= .55
        else:
            profile -= .72
        for i in range(1,len(profile)):
            maximum_drop = max(.09,np.linalg.norm(pts[i]-pts[i-1])*.035)
            profile[i]=np.clip(profile[i],profile[i-1]-maximum_drop,profile[i-1]+.035)
        sat=pts[1:]-pts[:-1]
        lengths=np.linalg.norm(sat,axis=1)
        for i in np.where(lengths>.001)[0]:
            sections.append((pts[i],pts[i+1],float(profile[i]),float(profile[i+1]),sat[i]/lengths[i],group))
        polygons=[]
        for index in existing_index.query(line,predicate="intersects"):
            identity,poly,tags=existing[index]
            share=line.intersection(poly).length
            if share>4 and (tags.get("name")==group or tags.get("water")=="river" or
                           (share>=max(7,poly.length*.16) and poly.area<share*63)):
                polygons.append(poly.intersection(line.buffer(58,quad_segs=3)))
                handled.add(identity)
        body=unary_union(polygons)
        missing=line.difference(body.buffer(2.5))
        fill=missing.buffer(6.5 if group=="Miljacka" else 5.4,quad_segs=3)
        groups[group].append(unary_union([body,fill]).intersection(extent))
    # Koševski potok beside the Đuro Đaković memorial is mapped as a
    # water polygon. Give it a cut bed and banks like the main channel.
    tributary = Point(-1320,128)
    for identity, polygon, tags in existing:
        if tags.get("water") != "stream" or polygon.distance(tributary) > 24:
            continue
        x0,z0,x1,z1 = polygon.bounds
        if z1-z0 > 180:
            continue
        centers = []
        for z in np.linspace(z0+.16,z1-.16,max(3,math.ceil((z1-z0)/2.7))):
            section=polygon.intersection(LineString([(x0-1,z),(x1+1,z)]))
            if not section.is_empty:
                centers.append((section.centroid.x,z))
        if len(centers) < 2:
            continue
        coords=np.asarray(centers)
        grade=elevation(coords[:,0],coords[:,1])-.87
        for i,(a,b) in enumerate(zip(coords,coords[1:])):
            vector=b-a
            sections.append((a,b,float(grade[i]),float(grade[i+1]),vector/np.linalg.norm(vector),"Miljacka"))
        exposed = road_clearance(context, polygon, (-1361, 18), "footway")
        groups["Miljacka"].append(exposed)
        handled.add(identity)
    groups={k:unary_union(v) for k,v in groups.items()}
    if "Miljacka" in groups:
        groups["Miljacka"] = road_clearance(
            context, groups["Miljacka"], (-475, 156), "secondary", "Obala Kulina bana", radius=65)
        groups["Miljacka"] = road_clearance(
            context, groups["Miljacka"], (-4142, 709), "residential", "Bihaćka")
        groups["Miljacka"] = eastern_track_bank(groups["Miljacka"], roads, centerlines)
    if "Bosna" in groups and "Miljacka" in groups:
        groups["Bosna"] = groups["Bosna"].difference(groups["Miljacka"])
    channel_polygon=unary_union(list(groups.values()))
    prepare_geometry(channel_polygon)
    for polygon in groups.values():
        prepare_geometry(polygon)
    segments=sections
    flow_tree=STRtree([LineString([a,b]) for a,b,*_ in sections])
    row_data=collections.defaultdict(list)
    for a,b,h0,h1,unit,group in sections:
        mid=(a+b)*.5
        row=[round(float(mid[0]),2),round(float(mid[1]),2),round(float(unit[0]),4),round(float(unit[1]),4),group]
        for tx in range(math.floor((mid[0]-35)/tile), math.floor((mid[0]+35)/tile)+1):
            for tz in range(math.floor((mid[1]-35)/tile), math.floor((mid[1]+35)/tile)+1):
                row_data[f"{tx}_{tz}"].append(row)
    print("River coverage:",[(k,round(p.area),p.bounds) for k,p in groups.items()],flush=True)

def profile_at(points):
    if not len(points):
        return np.array([])
    _,indices=flow_tree.query_nearest([Point(*p) for p in points],all_matches=False)
    start=np.array([segments[i][0] for i in indices])
    end=np.array([segments[i][1] for i in indices])
    y0=np.array([segments[i][2] for i in indices])
    y1=np.array([segments[i][3] for i in indices])
    vec=end-start
    f=np.clip(np.sum((points-start)*vec,axis=1)/np.sum(vec*vec,axis=1),0,1)
    return y0+(y1-y0)*f

def build_water(context):
    top_mesh,triangulate,tile = [context[k] for k in ("top_mesh","triangulate","TILE")]
    # Divide large riverbank polygons into short cells. This makes a long
    # channel follow sampled water levels without long spanning triangles.
    grid=context["GRID"]
    for name, polygon in groups.items():
        x0,z0,x1,z1=polygon.bounds
        for x in range(math.floor(x0/grid)*grid, math.ceil(x1/grid)*grid,grid):
            for z in range(math.floor(z0/grid)*grid,math.ceil(z1/grid)*grid,grid):
                cell = box(x,z,x+grid,z+grid)
                if not polygon.intersects(cell):
                    continue
                chunk=polygon.intersection(cell)
                parts=[chunk] if chunk.geom_type=="Polygon" else list(chunk.geoms) if hasattr(chunk,"geoms") else []
                for part in parts:
                    if part.geom_type!="Polygon" or part.area<1e-7:
                        continue
                    coords,indices=triangulate(segmentize(part,4))
                    ys=profile_at(coords)
                    key=(math.floor(part.centroid.x/tile),math.floor(part.centroid.y/tile))
                    top_mesh(key,name+"Water",coords,indices,ys)
                    top_mesh(key,"RiverBed",coords,indices,ys-1.82)
    print("Meshed water surfaces and riverbeds", flush=True)


def shore_heights(coords, coastline, elevation):
    heights = elevation(coords[:, 0], coords[:, 1])
    shore = dwithin(coastline, points(coords), 0.00001)
    heights[shore] = np.maximum(heights[shore], profile_at(coords[shore]) + 0.32)
    return heights


def add_shore_wall(tile, piece, coords, heights, coastline, add):
    # Walk the terrain's own cut edges so every bank cap shares the actual
    # terrain vertices, including bends and district boundaries.
    start = 0
    for ring in (piece.exterior, *piece.interiors):
        end = start + len(ring.coords) - 1
        a = coords[start:end]
        b = np.roll(a, -1, axis=0)
        midpoint = (a + b) * 0.5
        shore = dwithin(coastline, points(midpoint), 0.00001)
        if np.any(shore):
            top = np.column_stack((a[:, 0], heights[start:end], a[:, 1]))
            top_a, top_b = top[shore], np.roll(top, -1, axis=0)[shore]
            base_a, base_b = top_a.copy(), top_b.copy()
            base_a[:, 1] = profile_at(a[shore]) - 1.92
            base_b[:, 1] = profile_at(b[shore]) - 1.92
            faces = np.stack((base_a, top_a, base_b, base_b, top_a, top_b), axis=1)
            # Retaining masonry follows the built-up stretch of the
            # Miljacka. Use exposed earth on the rural banks.
            centers = midpoint[shore]
            masonry = ((centers[:, 0] > -3600) & (centers[:, 0] < 1750)
                       & (np.abs(centers[:, 1]) < 1200))
            if np.any(masonry):
                add(tile, "Bank", faces[masonry])
            if np.any(~masonry):
                add(tile, "EarthBank", faces[~masonry])
        start = end


def bridge_landings(line):
    """Continue wet endpoints in the direction of their mapped approach."""
    coords = list(line.coords)
    if not channel_polygon.intersects(line):
        return line
    for index, neighbor in ((0,1),(-1,-2)):
        end = np.asarray(coords[index])
        if not contains_xy(channel_polygon,*end):
            continue
        direction = end-np.asarray(coords[neighbor])
        length = np.linalg.norm(direction)
        if length < .001:
            continue
        direction /= length
        extension = end + np.arange(.25,14.25,.25)[:, None]*direction
        dry = ~intersects_xy(channel_polygon,extension[:,0],extension[:,1])
        banks = np.flatnonzero(dry[:-4] & dry[4:])
        if len(banks):
            landing = extension[banks[0]+4]
            if index == 0:
                coords.insert(0,landing)
            else:
                coords.append(landing)
    return LineString(coords)


def deck_height(points, t, center_y, name, normals, left_width, right_width):
    y0,y1=center_y[0],center_y[-1]
    rise=1.15 if not name else .9
    if name in HISTORIC_SPANS:
        rise=1.8 if name!="Rimski most" else 1.42
    deck = y0+(y1-y0)*t+rise*np.sin(np.pi*t)
    line = LineString(points)
    if not channel_polygon.intersects(line.buffer(max(left_width, right_width), quad_segs=1)):
        return np.maximum(deck,center_y)
    # Sample the full deck, including mapped side walks. A dry centerline
    # does not imply that a skewed or curved span clears the water.
    width = left_width + right_width
    clearance = np.full(len(points), -np.inf)
    for lateral in np.linspace(-left_width, right_width, max(3, math.ceil(width/.9)+1)):
        edge = points + normals * lateral
        wet = intersects_xy(channel_polygon, edge[:, 0], edge[:, 1])
        clearance[wet] = np.maximum(clearance[wet], profile_at(edge[wet]) + 1.05)
    run = np.r_[0.0, np.linalg.norm(np.diff(points, axis=0), axis=1).cumsum()]
    raise_by = clearance - deck
    influence = raise_by[:, None] - abs(run[:, None]-run[None, :]) * .075
    return deck + np.maximum(0.0, np.max(influence, axis=0))

HISTORIC_SPANS = {"Latinska ćuprija": 4, "Šeher-ćehajina ćuprija": 4,
                  "Kozija ćuprija": 1, "Rimski most": 7}


def build_bridge_shell(context, coords, normals, deck, half, walk_width, left, right, name):
    from details import quad

    a = coords - normals * (half + walk_width * left)
    b = coords + normals * (half + walk_width * right)
    bottom = deck - (0.31 if name in HISTORIC_SPANS else 0.43)
    low_a = np.column_stack((a[:, 0], bottom, a[:, 1]))
    low_b = np.column_stack((b[:, 0], bottom, b[:, 1]))
    if channel_polygon.intersects(LineString(coords)):
        # Drop the end caps into dry ground so raised approaches meet
        # the banks through solid abutments.
        run = np.r_[0.0, np.linalg.norm(np.diff(coords, axis=0), axis=1).cumsum()]
        approach = np.minimum(run, run[-1] - run)
        near_end = approach <= min(5.0, run[-1] * 0.2)
        for edge, underside in ((a, low_a), (b, low_b)):
            dry = ~contains_xy(channel_polygon, edge[:, 0], edge[:, 1])
            ends = near_end & dry
            ground = context["elevation"](edge[ends, 0], edge[ends, 1]) - 0.18
            underside[ends, 1] = np.minimum(bottom[ends], ground)
    top_a = np.column_stack((a[:, 0], deck + 0.105 * left, a[:, 1]))
    top_b = np.column_stack((b[:, 0], deck + 0.105 * right, b[:, 1]))
    material = "StoneUnderside" if name in HISTORIC_SPANS else "BridgeUnderside"
    key = context["key"]
    for i, midpoint in enumerate((coords[:-1] + coords[1:]) * 0.5):
        tile = key(*midpoint)
        j = i + 1
        quad(tile, material, low_a[i], low_a[j], low_b[j], low_b[i])
        quad(tile, material, low_a[i], top_a[i], top_a[j], low_a[j])
        quad(tile, material, low_b[j], top_b[j], top_b[i], low_b[i])
        for side, raised in ((-1,left),(1,right)):
            if not raised:
                continue
            curb = coords[[i,j]] + normals[[i,j]]*(side*half)
            lo = np.column_stack((curb[:,0],deck[[i,j]],curb[:,1]))
            hi = lo + [0,.105,0]
            face = [lo[0],hi[0],hi[1],lo[1]]
            quad(tile,material,*(face if side == 1 else face[::-1]))
    quad(key(*coords[0]), material, low_b[0], top_b[0], top_a[0], low_a[0])
    quad(key(*coords[-1]), material, low_a[-1], top_a[-1], top_b[-1], low_b[-1])


def build_bridge(context,line,source_dist,deck,left_width,right_width,tags,offset_h):
    from details import slab, quad
    add,key=context["add"],context["key"]
    if line.length<5:
        return
    name=tags.get("name","")
    water_bridge=channel_polygon.intersects(line)
    if not water_bridge and line.length<16:
        return
    spans=HISTORIC_SPANS.get(name,0)
    t=np.linspace(0,line.length,max(8,int(line.length/1.15)+1))
    points=np.array([line.interpolate(float(s)).coords[0] for s in t])
    heading=np.gradient(points,axis=0)
    heading/=np.maximum(np.linalg.norm(heading,axis=1)[:,None],.00001)
    # Match the road strip's deck; intermediate vertices follow the
    # selected bridge way and keep the parapets on the outer edges.
    y=np.interp(t,source_dist,deck)+offset_h
    if tags.get("wikidata") == "Q2118712":
        # The band wraps around the pedestrian deck at the center bend.
        mid = line.length*.49
        center = np.asarray(line.interpolate(mid).coords[0])
        direction = (np.asarray(line.interpolate(mid+4).coords[0])
                     - np.asarray(line.interpolate(mid-4).coords[0]))
        direction /= np.linalg.norm(direction)
        sideways = direction[::-1]*[-1,1]
        deck_y = np.interp(mid,t,y)
        tile = key(*center)
        ring = []
        for angle in np.linspace(0,2*np.pi,49):
            x,z = np.cos(angle),np.sin(angle)
            ring.append((np.sign(x)*abs(x)**.58,np.sign(z)*abs(z)**.63))
        def at(profile, outer, depth):
            x,z = profile
            point = center + sideways*x*(2.35 if outer else 2.03) + direction*depth
            return (point[0],deck_y+1.51+z*(2.12 if outer else 1.83),point[1])
        for a,b in zip(ring,ring[1:]):
            for d in (-.86,.86):
                face = [at(a,True,d),at(b,True,d),at(b,False,d),at(a,False,d)]
                quad(tile,"TramSteel",*(face[::-1] if d>0 else face))
            quad(tile,"TramSteel",at(a,True,.86),at(b,True,.86),at(b,True,-.86),at(a,True,-.86))
            quad(tile,"TramSteel",at(b,False,.86),at(a,False,.86),at(a,False,-.86),at(b,False,-.86))
    for side in (-1,1):
        normals=heading[:,[1,0]]*[-1,1]
        width = right_width if side == 1 else left_width
        edge=points+normals*(width-.07)*side
        bottom=profile_at(points) if water_bridge else y-2.4
        for i,(a,b) in enumerate(zip(edge,edge[1:])):
            part_width=np.linalg.norm(b-a)
            if part_width<.02:
                continue
            depth=.22 if spans else .10
            tile=key(*(a+b)*.5)
            d=(b-a)/part_width
            outn=d[[1,0]]*[1,-1]*side*-1
            roof_a,roof_b=y[i],y[i+1]
            aa=a+outn*depth
            bb=b+outn*depth
            mat="BridgeStone" if spans else "Concrete"
            def V(p,z):return [p[0],z,p[1]]
            def face(m,a,b,c,d):
                quad(tile,m,a,b,c,d) if side==1 else quad(tile,m,d,c,b,a)
            if spans:
                span=line.length/spans
                arch=lambda q: math.sqrt(max(0,1-min(1,abs((q%span)-span*.5)/(span*.40))**2))
                f,g=arch(t[i]),arch(t[i+1])
                foot_a=min(bottom[i]-.30+f*max(.72,roof_a-bottom[i]-.50),roof_a-.33)
                foot_b=min(bottom[i+1]-.30+g*max(.72,roof_b-bottom[i+1]-.50),roof_b-.33)
                if water_bridge:
                    foot_a -= 1.65 * (1-f)**4
                    foot_b -= 1.65 * (1-g)**4
                face(mat,V(a,foot_a),V(a,roof_a+.76),V(b,roof_b+.76),V(b,foot_b))
                face(mat,V(bb,foot_b),V(bb,roof_b+.76),V(aa,roof_a+.76),V(aa,foot_a))
                face("Trim",V(a,roof_a+.76),V(aa,roof_a+.76),V(bb,roof_b+.76),V(b,roof_b+.76))
                face(mat,V(a,foot_a),V(b,foot_b),V(bb,foot_b),V(aa,foot_a))
                if i == 0:
                    face(mat,V(aa,foot_a),V(aa,roof_a+.76),V(a,roof_a+.76),V(a,foot_a))
                if i == len(edge)-2:
                    face(mat,V(b,foot_b),V(b,roof_b+.76),V(bb,roof_b+.76),V(bb,foot_b))
                other_a=points[i]-normals[i]*(left_width-.07)
                other_b=points[i+1]-normals[i+1]*(left_width-.07)
                if side==1:
                    # Soffit connects both stone spandrels across the arch.
                    quad(tile,"StoneUnderside",V(a,foot_a),V(other_a,foot_a),V(other_b,foot_b),V(b,foot_b))
            else:
                face("Metal",V(aa,roof_a+.88),V(aa,roof_a+.97),V(bb,roof_b+.97),V(bb,roof_b+.88))
                face("Metal",V(bb,roof_b+.88),V(bb,roof_b+.97),V(aa,roof_a+.97),V(aa,roof_a+.88))
                # Rail walls share the same top and underside, both textured.
                face("Metal",V(a,roof_a+.97),V(aa,roof_a+.97),V(bb,roof_b+.97),V(b,roof_b+.97))
                face("Metal",V(a,roof_a+.88),V(b,roof_b+.88),V(bb,roof_b+.88),V(aa,roof_a+.88))
                if i == 0:
                    face("Metal",V(aa,roof_a+.88),V(aa,roof_a+.97),V(a,roof_a+.97),V(a,roof_a+.88))
                if i == len(edge)-2:
                    face("Metal",V(b,roof_b+.88),V(b,roof_b+.97),V(bb,roof_b+.97),V(bb,roof_b+.88))
                foot= a+d*.018
                slab(tile,"Metal",foot-d*.05,foot+d*.05,roof_a+.02,roof_a+.97,.10)
                if i%9==3 and part_width>.55:
                    mid=(a+b)*.5-outn*.57
                    ground = (profile_at(mid[None,:])[0]-2.05 if contains_xy(channel_polygon,*mid)
                              else context["elevation"](*mid)-.18)
                    pier_top = min(roof_a,roof_b)-.26
                    if pier_top-ground>.24:
                        slab(tile,"Concrete",mid-d*.38,mid+d*.38,ground,pier_top,.52)
