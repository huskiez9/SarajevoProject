"""Build projecting details for long building fronts along the Sarajevo corridor."""
import math

import numpy as np
from shapely.geometry import Point

import details


WORKSHOPS = {"industrial", "warehouse"}
SHOP_FRONTS = {"commercial", "retail", "supermarket"}
RESIDENTIAL = {"apartments", "residential", "terrace", "dormitory"}


def build(poly, tags, tile, facade, grade, roof, *, historic):
    center = poly.representative_point()
    if not (-6500 < center.x < 580 and -1150 < center.y < 1810):
        return
    if (tags.get("building:part") or tags.get("wikidata") in details.HERITAGE_FACADES
            or tags.get("wikidata") in details.CIVIC_FACADES):
        return
    kind = tags.get("building", "")
    if (kind in {"church", "cathedral", "synagogue", "mosque", "chapel", "stadium", "grandstand"}
            or facade in {"Sacred", "CityHall", "Bazaar", "Shed"}):
        return
    workshop = kind in WORKSHOPS and not historic and facade != "PeriodFacade"
    if roof-grade < (5.1 if workshop else 9.6) or poly.area < 195:
        return
    style = "workshop" if workshop else "masonry" if historic or facade == "PeriodFacade" else "apartment"
    if kind in {"government", "public", "office", "university", "school", "hospital", "hotel"}:
        style = "masonry"
    pace = {"LargeLime": 3.45, "LargeStone": 3.84, "LargeOchre": 3.12, "LargeBrick": 3.84,
            "Commercial": 3.80, "Industrial": 3.80}.get(facade, 3.05)
    residential = kind in RESIDENTIAL or facade in {"Apartment", "LargeLime", "LargeOchre", "Facade"}
    candidates = []
    outline = np.asarray(poly.exterior.coords)
    for a, b in zip(outline[:-1], outline[1:]):
        length = np.linalg.norm(b-a)
        if length < 21.5:
            continue
        axis = (b-a)/length
        outward = np.array([axis[1], -axis[0]])
        center = (a+b)*.5
        point = Point(*(center+outward*2.0))
        street = details.frontage.nearest(point)
        if street is None:
            continue
        distance = point.distance(details.frontage.geometries[street])
        if distance > 43 or not details.clear_projection(poly, a+axis*.6, b-axis*.6, outward, .81):
            continue
        candidates.append((distance - min(length, 58)*.16, length, a, b, axis, outward))
    for _, length, a, b, axis, outward in sorted(candidates, key=lambda edge: edge[0])[:2]:
        face(tile, style, residential, kind in SHOP_FRONTS, length, a, b, axis, outward, grade, roof, pace, poly)


def face(tile, style, residential, shopfront, length, a, b, axis, outward, grade, roof, pace, poly):
    seed = abs(round(a[0]*117 + a[1]*337))
    masonry = style == "masonry"
    surface = "FrontageStone" if masonry else "FrontageConcrete"
    near, far = a+axis*.18, b-axis*.18
    # A two-step cornice catches sunlight while the lower projection casts a shadow.
    for bottom, height, depth in ((-.54,.15,.21),(-.39,.21,.36),(-.18,.14,.49)):
        details.slab(tile, surface, near, far, roof+bottom, roof+bottom+height, depth)
    stories = math.floor((roof-grade-.5)/pace)
    if masonry and stories >= 4:
        for level in range(3, stories, 3):
            course = grade+level*pace+.17
            details.slab(tile, surface, near, far, course, course+.16, .24)
    if style == "workshop":
        loading_front(tile, length, a, axis, outward, roof, poly)
    else:
        upper_front(tile, masonry, residential, length, a, axis, outward, grade, roof, pace, poly, seed)
        if shopfront:
            shop_row(tile, length, a, axis, outward, roof, poly)
    gutter = min(1.35,length*.08)
    offsets = (gutter,length-gutter) if length >= 45 else (gutter if seed%2 else length-gutter,)
    for offset in offsets:
        end = a+axis*offset
        g = float(details.elevation(*end))
        # Bring downpipes off the cornice and step away from the foundation at the outlet.
        top = end+outward*.19
        bottom = end+outward*.27
        details.slab(tile,"FrontageMetal",top-axis*.045,top+axis*.045,g+.49,roof-.25,.088)
        details.slab(tile,"FrontageMetal",bottom-axis*.047,bottom+axis*.047,g+.23,g+.59,.09)
        for height in np.arange(g+1.65,roof-.54,5.15):
            details.slab(tile,"FrontageMetal",end-axis*.075,end+axis*.075,height,height+.072,.25)


def upper_front(tile, masonry, residential, length, a, axis, outward, grade, roof, pace, poly, seed):
    spacing = length / max(5,round(length/3.5))
    bays = round(length/spacing)
    placed = 0
    for bay in range(1,bays-1):
        center = a+axis*(bay+.5)*spacing
        if masonry and bay%2 == 1:
            # Stone brackets give long, continuous eaves a readable rhythm on foot.
            for side in (-1,1):
                bracket = center+axis*side*spacing*.23
                for bottom, height, depth in ((-.88,.25,.20),(-.63,.28,.35)):
                    details.slab(tile,"FrontageStone",bracket-axis*.065,bracket+axis*.065,
                                 roof+bottom,roof+bottom+height,depth)
        if (bay+seed)%4 != (1 if masonry else 2) or placed >= 2:
            continue
        if not masonry and not residential:
            continue
        if not details.clear_projection(poly,center-axis*1.25,center+axis*1.25,outward,1.02):
            continue
        for level in range(2 if masonry else 1, min(7, int((roof-grade-2.66)/pace)+1),
                           3 if masonry else 2):
            y = grade+pace*(level+.50)-1.10
            balcony(tile,center,axis,outward,y,min(spacing*.81,2.65),masonry)
        placed += 1
    if not masonry and residential and roof-grade > 11.5 and seed%2 == 0:
        at = a+axis*(spacing*(1.33 if seed%4 == 0 else bays-1.33))
        details.ac_unit(tile,at,axis,grade+6.75)


def balcony(tile, center, axis, normal, y, width, masonry):
    left,right = center-axis*width*.5,center+axis*width*.5
    depth = .80 if masonry else .96
    details.slab(tile,"FrontageDeck",left,right,y-.21,y,depth)
    details.opening(tile,center,axis,y+.025,1.27,2.18,"CivicGlass",False,"FrontageStone")
    material = "FrontageMetal"
    top = y+1.02
    rail_a,rail_b = left+normal*(depth-.03),right+normal*(depth-.03)
    details.slab(tile,material,rail_a,rail_b,top-.056,top,.050)
    details.slab(tile,material,rail_a,rail_b,y+.16,y+.20,.038)
    count = max(6, round(width/(.30 if masonry else .40)))
    for fraction in np.linspace(.02,.98,count):
        p = rail_a + (rail_b-rail_a)*fraction
        details.slab(tile,material,p-axis*.029,p+axis*.029,y+.14,top-.035,.051)
    for side, end in ((1,left),(-1,right)):
        details.slab(tile,material,end,end+normal*(depth-.02),top-.055,top,.046)
        p = end+axis*side*.075
        details.slab(tile,"FrontageStone" if masonry else "FrontageConcrete",
                     p-axis*.084,p+axis*.084,y-.57,y-.20,depth*.55)


def shop_row(tile, length, a, axis, normal, roof, poly):
    bays = min(4, max(2, round(length/8.0)))
    for bay in range(bays):
        center = a + axis*(bay+.5)*length/bays
        width = min(4.3, length/bays*.70)
        if not details.clear_projection(poly,center-axis*width*.53,center+axis*width*.53,normal,.86):
            continue
        floor = max(float(details.elevation(*(center+axis*end*width*.5))) for end in (-1,0,1))
        if roof-floor < 3.68:
            continue
        # Keep the center of the frontage clear for doors already placed by the city bake.
        if bays%2 and bay == bays//2:
            continue
        details.shop_front(tile, center, axis, floor, width, False, canopy=False)
        span = axis * width * .54
        details.slab(tile,"FrontageMetal",center-span,center+span,floor+2.97,floor+3.08,.74)


def loading_front(tile, length, a, axis, normal, roof, poly):
    for fraction in (.24,.52,.77):
        center = a+axis*(length*fraction)
        floor = max(float(details.elevation(*(center+axis*side*1.40))) for side in (-1,0,1))+.16
        width = min(3.16,length*.17)
        if (roof-floor < 4.15
                or not details.clear_projection(poly,center-axis*(width*.6),center+axis*(width*.6),normal,.96)):
            continue
        left,right = center-axis*width*.5,center+axis*width*.5
        details.slab(tile,"DockShutter",left,right,floor,floor+2.81,.07)
        for edge in (left,right):
            details.slab(tile,"FrontageConcrete",edge-axis*.10,edge+axis*.10,floor-.1,floor+3.05,.22)
        details.slab(tile,"FrontageMetal",left-axis*.38,right+axis*.38,floor+3.15,floor+3.28,.92)
        for side in (-1,1):
            p = center+axis*side*(width*.60)+normal*.42
            details.tower(tile,"DockBollard",p,[(floor-.28,.092),(floor+.71,.092),
                          (floor+.77,.072)],8)
