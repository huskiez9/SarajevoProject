"""Projecting construction details on the existing mapped building envelopes."""
import numpy as np
from shapely.geometry import LineString, Point

import details


CUSTOM = {
    "Sacred", "CityHall", "BegovaPlaster", "PaleMosqueStone", "CarevaPlaster",
    "FerhadijaStone", "SvrzoPlaster", "DespicWall", "MarkaleWall", "AcademyWall",
    "AlipasinaWall", "MagribijaWall", "PresidencyWall", "TheatreWall", "InatWall",
}
HOUSES = {"yes", "house", "residential", "detached", "semidetached_house", "terrace"}
INDUSTRIAL = {"industrial", "warehouse", "retail", "supermarket"}


def edge_list(poly):
    ring = np.asarray(poly.exterior.coords)
    for index, (a,b) in enumerate(zip(ring[:-1],ring[1:])):
        span = np.linalg.norm(b-a)
        if span >= 1.8:
            axis = (b-a)/span
            yield span,index,a,b,axis,np.array([axis[1],-axis[0]])


def build(tile, poly, tags, facade, grade, roof_floor, roof_material, roof_height, *, pitched, ridge=None):
    kind = tags.get("building", "")
    if (facade in CUSTOM or tags.get("building:part")
            or kind in {"roof", "stadium", "grandstand", "carport", "shed", "garage", "garages",
                        "mosque", "church", "cathedral", "chapel", "synagogue", "tower", "clock_tower"}
            or poly.area < 28):
        return 0
    center = np.asarray(poly.representative_point().coords[0])
    stories = roof_floor - grade
    seed = abs(round(center[0]*231.7 + center[1]*483.1))
    small_house = kind in HOUSES and poly.area < 300 and stories < 10.6
    masonry = facade in {"PeriodFacade", "Stone", "Brick", "LargeStone", "LargeOchre", "Institution"}
    finish = "DarkWood" if pitched and small_house else "FrontageStone" if masonry else "FrontageConcrete"
    edges = sorted(edge_list(poly), key=lambda item: -item[0])
    framed_eaves = 0
    for span,_,a,b,axis,normal in edges[:4 if not small_house else 3]:
        if pitched and abs(roof_height(a)-roof_height(b)) > .36:
            continue
        eave_width = .45 if pitched and small_house else .32 if pitched else .19
        if not details.clear_projection(poly,a+axis*.16,b-axis*.16,normal,max(.35,eave_width+.04)):
            continue
        finish_eave(tile, a, b, axis, normal, roof_height, finish, eave_width)
        if small_house and pitched and span >= 3.6 and seed % 4 == 0 and framed_eaves < 2:
            exposed_rafters(tile, a, b, axis, roof_height, eave_width)
            framed_eaves += 1

    if small_house and ridge is not None:
        ridge_tiles(tile, poly, *ridge, roof_height, roof_material)
    if small_house and pitched and seed % 7 == 1:
        roof_drain(tile, poly, edges, roof_height, grade, seed)
    if pitched and small_house and (seed%5 != 0):
        chimney(tile, poly, center, roof_height, seed, roof_material)
    elif not pitched and stories > 8.6 and poly.area > 95 and seed%3 != 0:
        rooftop_access(tile, poly, center, roof_height(center), masonry, seed)
    if masonry and stories > 6.8:
        masonry_details(tile, poly, edges, grade, roof_floor, facade)
    elif small_house and stories > 4.75 and seed%3 != 0:
        house_entry(tile, poly, edges, grade, roof_floor, facade)
    elif kind in INDUSTRIAL and roof_floor-grade > 4.0:
        workshop_ribs(tile, poly, edges, grade, roof_floor)
    return 1


def finish_eave(tile, a, b, axis, normal, roof_height, material, width):
    a,b = a+axis*.045,b-axis*.045
    outer_a,outer_b = a+normal*width,b+normal*width
    top_a,top_b = roof_height(a)-.045,roof_height(b)-.045
    depth = .16
    def p(coord, height):
        return (coord[0],height,coord[1])
    # Open only on the side buried in the existing wall.
    details.quad(tile,material,p(outer_a,top_a-depth),p(outer_a,top_a),
                 p(outer_b,top_b),p(outer_b,top_b-depth))
    details.quad(tile,material,p(a,top_a),p(b,top_b),
                 p(outer_b,top_b),p(outer_a,top_a))
    details.quad(tile,material,p(a,top_a-depth),p(outer_a,top_a-depth),
                 p(outer_b,top_b-depth),p(b,top_b-depth))


def exposed_rafters(tile, a, b, axis, roof_height, eave_width):
    span = np.linalg.norm(b-a)
    count = min(6, max(3, round(span/1.60)))
    for offset in np.linspace(.45, span-.45, count):
        at = a + axis*offset
        y = roof_height(at)
        details.slab(tile, "DarkWood", at-axis*.060, at+axis*.060,
                     y-.29, y-.13, eave_width+.015)


def ridge_tiles(tile, poly, center, axis, roof_height, material):
    reach = np.linalg.norm(np.asarray(poly.bounds)[2:] - np.asarray(poly.bounds)[:2])
    line = LineString([center-axis*reach, center+axis*reach])
    ridge = line.intersection(poly.buffer(-.27, quad_segs=1))
    normal = np.array([axis[1],-axis[0]])
    cap = "FrontageMetal" if material == "SlateRoof" else "Terracotta"
    for segment in getattr(ridge, "geoms", [ridge]):
        if segment.geom_type != "LineString" or segment.length < 1.4:
            continue
        a, b = np.asarray(segment.coords)[[0,-1]]
        ridge_y = roof_height((a+b)*.5)
        # A low three-facet cap follows the same crest as the host roof.
        profile = [(-.15,-.085),(-.075,.055),(.075,.055),(.15,-.085)]
        for (left, low), (right, high) in zip(profile, profile[1:]):
            def vertex(point, offset, rise):
                x,z = point + normal*offset
                return x, ridge_y+rise, z
            details.quad(tile, cap, vertex(a,left,low), vertex(b,left,low),
                         vertex(b,right,high), vertex(a,right,high))


def roof_drain(tile, poly, edges, roof_height, grade, seed):
    ordered = sorted(edges, key=lambda edge: roof_height((edge[2]+edge[3])*.5))
    for span,_,a,b,axis,normal in ordered:
        if span < 4.8 or abs(roof_height(a)-roof_height(b)) > .17:
            continue
        start, end = a+axis*.19, b-axis*.19
        if not details.clear_projection(poly,start,end,normal,.54):
            continue
        height = (roof_height(a)+roof_height(b))*.5
        depths = (.35,.48)
        gutter_start, gutter_end = start+normal*depths[0], end+normal*depths[0]
        details.slab(tile, "FrontageMetal", gutter_start, gutter_end, height-.26,
                     height-.145, depths[1]-depths[0])
        point = a+axis*.67 if seed%2 == 0 else b-axis*.67
        ground = float(details.elevation(*point))
        if height-max(ground,grade-1.2) > 2.0:
            pipe = point + normal*.10
            details.slab(tile, "FrontageMetal", pipe-axis*.042, pipe+axis*.042,
                         max(ground,grade-1.2)+.24, height-.46, .085)
            head = point+normal*.14
            details.slab(tile, "FrontageMetal", head-axis*.055, head+axis*.055,
                         height-.53,height-.23,.30)
        return


def clear_roof(poly, at, radius):
    point = Point(*at)
    return poly.contains(point) and poly.boundary.distance(point) > radius


def chimney(tile, poly, center, roof_height, seed, roof_material):
    rectangle = np.asarray(poly.minimum_rotated_rectangle.exterior.coords)[:4]
    edges = np.roll(rectangle,-1,axis=0)-rectangle
    axis = edges[np.argmax(np.linalg.norm(edges,axis=1))]
    axis /= np.linalg.norm(axis)
    point = center+axis*(1.1 if seed%2 else -.91)
    if not clear_roof(poly,point,.59):
        return
    y = roof_height(point)
    height = (1.05,1.39,1.72)[seed%3]
    # Keep the shaft buried into the roof and finish it with a projecting cap.
    body = "FrontageStone" if roof_material == "SlateRoof" else "Brick"
    for material, width, bottom, top in (
        (body,.32,y-.26,y+height), ("FrontageStone",.40,y+height,y+height+.15)):
        normal = np.array([axis[1],-axis[0]])
        back = point-normal*width
        details.slab(tile,material,back-axis*width,back+axis*width,bottom,top,width*2)
    details.tower(tile,"FrontageMetal",point,[(y+height+.14,.13),(y+height+.30,.11)],6)


def rooftop_access(tile, poly, center, y, masonry, seed):
    axis = np.array([1.,0.]) if seed%2 == 0 else np.array([0.,1.])
    at = center+axis*.75
    if not clear_roof(poly,at,1.35):
        return
    finish = "FrontageStone" if masonry else "FrontageConcrete"
    details.slab(tile,finish,at-axis*.79,at+axis*.79,y-.09,y+1.72,1.18)
    details.slab(tile,"FrontageMetal",at-axis*.88,at+axis*.88,y+1.72,y+1.83,1.31)


def masonry_details(tile, poly, edges, grade, roof, facade):
    for span,_,a,b,axis,normal in edges[:2]:
        if span < 5.4 or not details.clear_projection(poly,a+axis*.22,b-axis*.22,normal,.32):
            continue
        # Bases and corner blocks are thicker than the plaster between them.
        if abs(float(details.elevation(*a))-float(details.elevation(*b))) < 1.15:
            details.slab(tile,"FrontageStone",a+axis*.11,b-axis*.11,grade-.46,grade+.68,.15)
        for p in (a+axis*.32,b-axis*.32):
            for y in np.arange(grade+1.28,roof-.68,1.10):
                width = .23 if round((y-grade)/1.10)%2 else .29
                details.slab(tile,"FrontageStone",p-axis*width,p+axis*width,y,y+.30,.105)
        if facade == "PeriodFacade" and span >= 7.0:
            bays = round(span/3.5)
            spacing = span/bays
            for bay in range(bays):
                p = a+axis*(bay+.5)*spacing
                width = min(.78,spacing*.23)
                for story in range(1,min(3,int((roof-grade)/3.05))):
                    center = grade+(story+.50)*3.05
                    details.slab(tile,"FrontageStone",p-axis*width,p+axis*width,
                                 center-.93,center-.86,.15)
                    details.slab(tile,"FrontageStone",p-axis*(width+.035),p+axis*(width+.035),
                                 center-.86,center-.80,.24)
                    details.slab(tile,"FrontageStone",p-axis*width,p+axis*width,
                                 center+.82,center+.94,.115)
        if 9.8 < roof-grade and span > 10:
            band = grade+3.11
            for rise, height, depth in ((-.045,.060,.13),(.015,.106,.23),(.121,.050,.18)):
                details.slab(tile, "FrontageStone", a+axis*.10, b-axis*.10,
                             band+rise, band+rise+height, depth)


def house_entry(tile, poly, edges, grade, roof, facade):
    if not edges or facade == "Bazaar":
        return
    # The longest clear side gets a shallow plinth and two timber eave supports.
    span,_,a,b,axis,normal = edges[0]
    if not 4.5 <= span <= 18 or not details.clear_projection(poly,a+axis*.18,b-axis*.18,normal,.33):
        return
    if abs(float(details.elevation(*a))-float(details.elevation(*b))) < .85:
        mid = (a+b)*.5
        for start,end in ((a+axis*.11,mid-axis*1.15),(mid+axis*1.15,b-axis*.11)):
            details.slab(tile,"Plinth",start,end,grade-.44,grade+.40,.105)
    for f in (.19,.81):
        p = a+(b-a)*f
        details.slab(tile,"DarkWood",p-axis*.075,p+axis*.075,roof-.54,roof-.08,.23)


def workshop_ribs(tile, poly, edges, grade, roof):
    if not edges:
        return
    span,_,a,b,axis,normal = edges[0]
    if span < 13 or not details.clear_projection(poly,a+axis*.45,b-axis*.45,normal,.31):
        return
    for fraction in np.linspace(.08,.92,min(8,round(span/5.0))):
        p = a+(b-a)*fraction
        details.slab(tile,"FrontageConcrete",p-axis*.12,p+axis*.12,grade-.32,roof-.16,.19)
