import math
import numpy as np
from shapely.geometry import LineString, Point, Polygon, box
from shapely.geometry.polygon import orient
from shapely.strtree import STRtree
from shapely.ops import unary_union

def attach(context):
    global add, elevation, top_mesh, triangulate, key
    add, elevation, top_mesh, triangulate, key = [context[k] for k in ('add','elevation','top_mesh','triangulate','key')]

def quad(tile, material, a,b,c,d):
    add(tile,material,[a,b,c,a,c,d])

def tower(tile, material, center, profile, sides=12, angle=0):
    cx, cz = center
    theta = np.arange(sides)*2*math.pi/sides+angle
    unit = np.column_stack((np.cos(theta),np.sin(theta)))
    for (y0,r0),(y1,r1) in zip(profile,profile[1:]):
        a=np.column_stack((cx+unit[:,0]*r0,np.full(sides,y0),cz+unit[:,1]*r0))
        b=np.column_stack((cx+unit[:,0]*r1,np.full(sides,y1),cz+unit[:,1]*r1))
        a1=np.roll(a,-1,axis=0); b1=np.roll(b,-1,axis=0)
        add(tile,material,np.stack((a,b,a1,a1,b,b1),axis=1))
    y,r=profile[0]
    if r>.008:
        ring=np.column_stack((cx+unit[:,0]*r,np.full(sides,y),cz+unit[:,1]*r))
        cen=np.tile([cx,y,cz],(sides,1))
        add(tile,material,np.stack((ring,np.roll(ring,-1,axis=0),cen),axis=1))
    y,r=profile[-1]
    if r>.008:
        ring=np.column_stack((cx+unit[:,0]*r,np.full(sides,y),cz+unit[:,1]*r))
        cen=np.tile([cx,y,cz],(sides,1))
        add(tile,material,np.stack((ring,cen,np.roll(ring,-1,axis=0)),axis=1))

def slab(tile, material, start,end,low,high,depth):
    direction=end-start
    length=np.linalg.norm(direction)
    if length<.06:return
    u=direction/length
    n=np.array([u[1],-u[0]])
    aa=start+n*depth; bb=end+n*depth
    def at(p,y): return [p[0],y,p[1]]
    quad(tile,material,at(aa,low),at(aa,high),at(bb,high),at(bb,low))
    quad(tile,material,at(end,low),at(end,high),at(start,high),at(start,low))
    quad(tile,material,at(start,low),at(aa,low),at(bb,low),at(end,low))
    quad(tile,material,at(start,high),at(end,high),at(bb,high),at(aa,high))
    quad(tile,material,at(start,low),at(start,high),at(aa,high),at(aa,low))
    quad(tile,material,at(bb,low),at(bb,high),at(end,high),at(end,low))

def opening(tile, center, u, floor, width, height, kind, arch=False, masonry="Trim"):
    n=np.array([u[1],-u[0]])
    start,end=center-u*(width*.5),center+u*(width*.5)
    lip=.12 if kind in ("Door","MosqueDoor","ChurchDoor","ShopGlass") else .09
    rim=width*.11 if arch else .10
    def at(p,y,d):
        q=p+n*d
        return [q[0],floor+y,q[1]]
    def panel(a,b,c,d,material):
        quad(tile,material,a,b,c,d)
    # Decorative panel is placed against the wall. Its reveal, return faces
    # and stone jambs project outward and catch independent shadows.
    spring=height-width*.5 if arch else height
    spring=max(.12,spring)
    def decal(points):
        if kind not in ("Door","MosqueDoor","ChurchDoor","BazaarDisplay","ArcadeDisplay","ApotekaDisplay","ApotekaSign"):
            add(tile,kind,points)
            return
        coords=np.asarray(points)
        x=(coords[:,[0,2]]-start) @ u / width
        y=1.0-(coords[:,1]-floor)/height
        add(tile,kind,coords,np.column_stack((x,y)))
    lo,hi,right,low=(at(start,0,.035),at(start,spring,.035),at(end,spring,.035),at(end,0,.035))
    decal([lo,hi,right,lo,right,low])
    slab(tile,masonry,start-u*rim,start, floor,floor+spring,lip)
    slab(tile,masonry,end,end+u*rim, floor,floor+spring,lip)
    if arch:
        r=width*.5
        lap=8
        for i in range(lap):
            a,b=np.pi*(i/lap),np.pi*((i+1)/lap)
            def arc(theta,rr,depth):
                return at(center+u*np.cos(theta)*rr,spring+np.sin(theta)*rr,depth)
            intr_a,intr_b=arc(a,r,lip),arc(b,r,lip)
            out_a,out_b=arc(a,r+rim,lip),arc(b,r+rim,lip)
            panel(out_a,intr_a,intr_b,out_b,masonry)
            panel(intr_b,intr_a,arc(a,r,.025),arc(b,r,.025),masonry)
            decal([at(center,spring,.035),arc(b,r,.035),arc(a,r,.035)])
    else:
        slab(tile,masonry,start-u*rim,end+u*rim,floor+spring,floor+spring+rim,lip)
    slab(tile,masonry,start-u*rim*1.3,end+u*rim*1.3,floor-.10,floor+.025,lip+.08)

def architectural_style(tags, center, simple):
    building=tags.get('building', tags.get('building:part',''))
    name=tags.get('name','')
    if building=="clock_tower":
        return "Sacred"
    if name=="Vijećnica":
        return "CityHall"
    if "Bezistan" in name:
        return "Sacred"
    if building in ("mosque","church","cathedral","chapel","synagogue","temple"):
        return "Sacred"
    if building in ("industrial","warehouse","garages","hangar","greenhouse","static_caravan"):
        return "Industrial"
    if building in ("commercial","retail","supermarket","kiosk","office","hotel"):
        return "Commercial"
    if building in ("apartments","dormitory"):
        return "Apartment"
    if building in ("school","civic","government","hospital","public","university","college","train_station","transportation"):
        return "Institution"
    if np.linalg.norm(center-np.array([120,-125]))<280 and simple not in ("Stone","Brick"):
        return "Bazaar"
    if building in ("shed","garage","outbuilding","farm_auxiliary","barn","stable","hut"):
        return "Utility"
    return simple

BAZAAR_STREETS = {"Sarači", "Kazandžiluk", "Bravadžiluk", "Kujundžiluk", "Aščiluk", "Halači", "Kovači"}
HABSBURG_STREETS = {"Ferhadija", "Maršala Tita", "Kralja Tvrtka", "Kranjčevićeva",
                    "Valtera Perića", "Radićeva", "Šenoina", "Ćemaluša", "Zelenih beretki",
                    "Branilaca Sarajeva", "Obala Kulina bana", "Kulovića", "Gimnazijska"}


def street_context(roads):
    global period_streets, period_index
    period_streets = [(line, "bazaar" if tags["name"] in BAZAAR_STREETS else "habsburg")
                      for line, tags in roads
                      if tags.get("name") in BAZAAR_STREETS | HABSBURG_STREETS]
    period_index = STRtree([line for line, _ in period_streets])


def habsburg_frontage(poly):
    if not civic_square.is_empty and poly.distance(civic_square) < 7:
        return True
    center = poly.representative_point()
    return any(period_streets[i][1] == "habsburg"
               for i in period_index.query(center, predicate="dwithin", distance=24))


def square_facing_wall(poly, tile, typical, roof, edges):
    for length, a, b, u, n in edges:
        midpoint = (a+b)*.5
        p = Point(*midpoint)
        if length < 5.2 or p.distance(civic_square) > 16:
            continue
        outside = Point(*(midpoint+n*1.6))
        if outside.distance(civic_square) >= p.distance(civic_square) or not clear_projection(poly,a+u*.14,b-u*.14,n,.37):
            continue
        slab(tile,"LedgeStone",a+u*.16,b-u*.16,roof-.35,roof-.14,.32)
        if roof-typical > 4.1:
            slab(tile,"LedgeStone",a+u*.12,b-u*.12,typical+2.79,typical+2.96,.16)
        bays = max(1, round(length/3.25))
        for row in (3.15,6.17,9.19,12.21):
            if typical+row+2.25 > roof:
                break
            for j in range(bays):
                center = a+(b-a)*(j+.5)/bays
                opening(tile,center+n*.026,u,typical+row,1.10,1.83,"HistoricGlass",row==3.15,"LedgeStone")
        return


def liberation_square(square, features, roads, drape, polygons, tile_size):
    mapped_walks = [p for p,t in features if t.get("area") == "yes"
                    and t.get("highway") == "pedestrian" and p.intersects(square)]
    mapped_walks.extend(line.buffer(1.15, cap_style=2) for line,t in roads
                        if t.get("highway") == "footway" and line.intersects(square))
    frame = np.array([.993,-.118])
    cross = np.array([.118,.993])
    board = np.array([-407.3,-20.1])
    monument = np.array([-427.31,-41.53])

    def rectangle(center, half_width, half_depth):
        return Polygon([center+frame*x+cross*z for x,z in
                        [(-half_width,-half_depth),(half_width,-half_depth),
                         (half_width,half_depth),(-half_width,half_depth)]])

    clear = unary_union([*mapped_walks, rectangle(board,4.4,4.4)])
    inset = square.difference(clear).buffer(-.86).buffer(.49)
    beds = unary_union([p for p in polygons(inset) if p.area > 35])
    civic_surface = square.difference(beds)
    paving = civic_surface.difference(rectangle(board, 3.52, 3.52))
    curb = beds.buffer(.23).difference(beds).intersection(civic_surface)
    x0,z0,x1,z1 = square.bounds
    tile_windows = [((tx,tz),box(tx*tile_size,tz*tile_size,(tx+1)*tile_size,(tz+1)*tile_size))
                    for tx in range(math.floor(x0/tile_size),math.ceil(x1/tile_size))
                    for tz in range(math.floor(z0/tile_size),math.ceil(z1/tile_size))]
    board_size = .88
    for tile, bounds in tile_windows:
        drape(tile,"SquarePaving",paving.intersection(bounds),lambda p: .068)
        drape(tile,"SquareLawn",beds.intersection(bounds),lambda p: .072)
        drape(tile,"SquareCurb",curb.intersection(bounds),lambda p: .104)
        for row in range(8):
            for col in range(8):
                pos = board+frame*(col-3.5)*board_size+cross*(row-3.5)*board_size
                cell = rectangle(pos,board_size*.5,board_size*.5)
                drape(tile,"ChessDark" if (row+col)%2 else "ChessLight",cell.intersection(bounds),lambda p: .081)

    tile = key(*board)
    for col,row,height,material in (
        (1,1,.46,"ChessLight"),(3,1,.70,"ChessLight"),(4,2,.56,"ChessLight"),
        (6,3,.42,"ChessLight"),(2,5,.44,"ChessDark"),(3,6,.66,"ChessDark"),
        (5,6,.46,"ChessDark"),(6,7,.56,"ChessDark"),
    ):
        pos = board+frame*(col-3.5)*board_size+cross*(row-3.5)*board_size
        base = float(elevation(*pos))+.073
        tower(tile,material,pos,[(base,.19),(base+.065,.19),(base+.13,.105),
              (base+height*.65,.064),(base+height*.74,.12),(base+height*.92,.09),
              (base+height,.04)],9)

    for center in (np.array([-439.1,-16.6]),np.array([-431.1,-13.3]),
                   np.array([-415.3,-33.2]),np.array([-424.2,-11.0])):
        if not civic_surface.covers(rectangle(center,1.05,.32)):
            continue
        tile = key(*center)
        seat = float(elevation(*center))+.54
        a,b = center-frame*.98-cross*.20,center+frame*.98-cross*.20
        slab(tile,"DarkWood",a,b,seat-.09,seat,.43)
        slab(tile,"DarkWood",a,b,seat+.12,seat+.43,.09)
        for shift in (-.76,.76):
            foot = center+frame*shift-cross*.20
            base = min(float(elevation(*(foot+cross*.42))),float(elevation(*foot)))-.035
            slab(tile,"StreetIron",foot-frame*.055,foot+frame*.055,base,seat-.05,.37)
            slab(tile,"StreetIron",foot-frame*.039,foot+frame*.039,seat-.07,seat+.38,.067)

    tile = key(*monument)
    grade = float(elevation(*monument))
    tower(tile,"LedgeStone",monument,[(grade-.18,1.32),(grade+.17,1.32),
                                     (grade+.21,.70),(grade+1.13,.49),(grade+1.16,.53)],12)
    def sculpture_tube(points, radius):
        # A closed square-section ribbon keeps the bronze visible from either approach.
        points = np.asarray(points)
        direction = np.gradient(points,axis=0)
        direction /= np.linalg.norm(direction,axis=1)[:,None]
        reference = np.array([0,0,1]) if abs(direction[0,2]) < .9 else np.array([1,0,0])
        across = np.cross(direction,reference)
        across /= np.maximum(np.linalg.norm(across,axis=1)[:,None],.0001)
        up = np.cross(direction,across)
        section = [points+(across*x+up*z)*radius for x,z in ((-1,-1),(-1,1),(1,1),(1,-1))]
        for left,right in zip(section,section[1:]+section[:1]):
            for i in range(len(points)-1):
                quad(tile,"Copper",left[i],left[i+1],right[i+1],right[i])
        for index, order in ((0,(0,3,2,1)),(-1,(0,1,2,3))):
            quad(tile,"Copper",*(section[i][index] for i in order))

    def figure_point(x,y,z=0):
        p = monument + frame*x + cross*z
        return [p[0],grade+y,p[1]]

    for side in (-1,1):
        sculpture_tube([figure_point(side*.19,1.13),figure_point(side*.13,1.57),
                        figure_point(side*.09,1.98)],.068)
        sculpture_tube([figure_point(side*.19,2.43),figure_point(side*.42,2.51),
                        figure_point(side*.64,2.91)],.047)
    tower(tile,"Copper",monument,[(grade+1.9,.15),(grade+2.19,.13),
                                  (grade+2.43,.24),(grade+2.51,.14)],10)
    tower(tile,"Copper",monument+cross*.035,[(grade+2.49,.075),(grade+2.59,.08),
                                            (grade+2.68,.117),(grade+2.80,.098),
                                            (grade+2.85,.035)],10)
    for axis in (frame,cross):
        ring = []
        for angle in np.linspace(0,2*np.pi,37):
            p = monument+axis*np.cos(angle)*1.27
            ring.append([p[0],grade+2.40+np.sin(angle)*1.24,p[1]])
        # The ring stays in one vertical plane, so a fixed normal is stable
        # even at points where the tangent becomes vertical.
        normal = np.array([axis[1],0,-axis[0]])*.022
        for i,(a,b) in enumerate(zip(ring,ring[1:])):
            angle_a, angle_b = i*np.pi/18, (i+1)*np.pi/18
            radial_a = np.array([axis[0]*np.cos(angle_a),np.sin(angle_a),axis[1]*np.cos(angle_a)])*.022
            radial_b = np.array([axis[0]*np.cos(angle_b),np.sin(angle_b),axis[1]*np.cos(angle_b)])*.022
            left = [a+normal+radial_a,a-normal+radial_a,a-normal-radial_a,a+normal-radial_a]
            right = [b+normal+radial_b,b-normal+radial_b,b-normal-radial_b,b+normal-radial_b]
            for j in range(4):
                k = (j+1)%4
                quad(tile,"Copper",left[j],right[j],right[k],left[k])


def clear_projection(poly, a, b, n, depth):
    footprint = Polygon((a+n*.045, b+n*.045, b+n*depth, a+n*depth))
    return not any(large_plots[i] is not poly
                   for i in large_neighbors.query(footprint, predicate="intersects"))


def street_face(poly, edges):
    ranked = []
    for length, a, b, u, n in edges:
        if length < 3.3:
            continue
        mid = (a+b)*.5
        foot = Point(*mid)
        for i in period_index.query(foot, predicate="dwithin", distance=18):
            line, period = period_streets[i]
            target = np.asarray(line.interpolate(line.project(foot)).coords[0])
            delta = target - mid
            distance = np.linalg.norm(delta)
            if distance < 1.45 or delta @ n < distance * .65:
                continue
            if not clear_projection(poly, mid-u*.65, mid+u*.65, n, distance-.20):
                continue
            ranked.append((distance - min(length, 12)*.23, distance, period,
                           (length, a, b, u, n)))
    if ranked:
        _, distance, period, edge = min(ranked, key=lambda item: item[0])
        return period, edge, distance
    return "", None, 0.0


def iron_balcony(tile, center, u, y, width, depth):
    n = np.array([u[1], -u[0]])
    left, right = center-u*width*.5, center+u*width*.5
    slab(tile,"LedgeStone",left,right,y-.22,y,depth)
    opening(tile,center+n*.01,u,y+.04,.98,1.98,"HistoricGlass",True,"LedgeStone")
    slab(tile,"StreetIron",left+n*(depth-.08),right+n*(depth-.08),y+.91,y+.97,.052)
    slab(tile,"StreetIron",left+n*(depth-.08),right+n*(depth-.08),y+.13,y+.17,.045)
    for t in np.linspace(.035,.965,max(6,round(width/.19))):
        bar = left+(right-left)*t+n*(depth-.07)
        slab(tile,"StreetIron",bar-u*.023,bar+u*.023,y+.12,y+.93,.043)
    for side in (-1,1):
        post = center+u*side*(width*.5-.034)
        a, b = post, post+n*(depth-.04)
        slab(tile,"StreetIron",a,b,y+.91,y+.97,.045)
        slab(tile,"StreetIron",a,b,y+.13,y+.17,.04)
        for t in (.32,.66,.96):
            p = a+(b-a)*t
            slab(tile,"StreetIron",p-u*.021,p+u*.021,y+.12,y+.93,.044)
        slab(tile,"LedgeStone",post-u*.105,post+u*.105,y-.62,y-.19,depth*.57)


def ac_unit(tile, center, u, y):
    n = np.array([u[1],-u[0]])
    left, right = center-u*.42, center+u*.42
    slab(tile,"ACHousing",left,right,y,y+.53,.29)
    for side in (-1,1):
        post = center+u*side*.28
        slab(tile,"Metal",post-u*.027,post+u*.027,y-.18,y-.06,.055)
        slab(tile,"Metal",post-u*.027,post+u*.027,y-.065,y+.018,.33)
    fan = center - u*.13 + n*.304
    rim = [fan + u*np.cos(t)*.181 for t in np.linspace(0,2*np.pi,13)]
    heights = y+.275 + np.sin(np.linspace(0,2*np.pi,13))*.181
    for a,b,ya,yb in zip(rim,rim[1:],heights,heights[1:]):
        add(tile,"ACGrille",[(fan[0],y+.275,fan[1]),(b[0],yb,b[1]),(a[0],ya,a[1])])
    for offset in (-.118,-.077,-.036,.005,.046,.087,.128):
        half = np.sqrt(.174**2-offset**2)
        slab(tile,"ACHousing",fan-u*half,fan+u*half,y+.275+offset,y+.289+offset,.012)
    pipe = right+n*.026
    slab(tile,"ACHousing",pipe-u*.027,pipe+u*.029,y-.47,y+.18,.043)


def period_details(poly, tile, typical, roof_floor, edges, period, edge, distance, facade):
    length, a, b, u, n = edge
    seed = abs(round(a[0]*173+a[1]*293))
    mid = (a+b)*.5
    if period == "bazaar":
        grade = max(float(elevation(*mid)), float(elevation(*(mid-u*.8))), float(elevation(*(mid+u*.8))))
        width = min(length-.54, 5.9)
        if width < 3.05 or roof_floor-grade < 3.19:
            return False
        depth = min(.89, distance*.43)
        if not clear_projection(poly, mid-u*(width*.5+.15), mid+u*(width*.5+.15), n, depth+.11):
            return False
        joinery = "BazaarGreen" if seed%5 == 0 else "BazaarOak"
        shop_front(tile,mid,u,grade,width,True,canopy=False,joinery=joinery)
        for side in (-1,1):
            stile = mid+u*side*(width*.5-.105)
            slab(tile,joinery,stile-u*.055,stile+u*.055,grade+.08,grade+2.95,.23)
        pitched_cap(tile,"TileRoof" if seed%3 else "Awning",mid-u*width*.5,mid+u*width*.5,
                    grade+2.78,depth,min(.31,roof_floor-grade-2.88))
        return True

    if roof_floor-typical < 7.7:
        return False
    width = min(2.65,length*.47)
    depth = min(.96,distance*.42)
    if (length >= 4.8 and depth > .57
            and clear_projection(poly,mid-u*width*.52,mid+u*width*.52,n,depth+.08)):
        y = typical+3.45
        iron_balcony(tile,mid,u,y,width,depth)
        if seed%4 == 0 and roof_floor-y > 5.85:
            iron_balcony(tile,mid,u,y+3.5,width*.85,depth*.83)
    if facade not in LARGE_MATERIALS and length > 4.9:
        slab(tile,"LedgeStone",a+u*.12,b-u*.12,roof_floor-.39,roof_floor-.18,.20)
    if seed%3 == 0 and facade not in ("Sacred","Institution"):
        # Keep modern equipment on a secondary, clear wall where possible.
        for span, l, r, axis, outward in sorted(edges, key=lambda v: -v[0]):
            if l is a or span < 3.1:
                continue
            at = l+(r-l)*(.36 if seed%2 else .62)
            if clear_projection(poly,at-axis*.52,at+axis*.52,outward,.52):
                ac_unit(tile,at,axis,typical+3.02)
                break
    return False


def detail_building(poly,tags,tile,facade,typical,roof_floor, *, central_frontage):
    rect=np.asarray(poly.exterior.coords)[:-1]
    center=np.asarray(poly.representative_point().coords[0])
    building=tags.get('building',"")
    name=tags.get('name',"")
    historic_core=np.linalg.norm(center-np.array([130,-125]))<320
    religious = tags.get("amenity") == "place_of_worship" or building in (
        "mosque", "church", "cathedral", "chapel", "synagogue", "temple", "monastery")
    major=facade=="CityHall" or religious
    edges=[]
    for a,b in zip(rect,np.roll(rect,-1,axis=0)):
        length=np.linalg.norm(b-a)
        if length<1.55:continue
        direction=(b-a)/length
        normal=np.array([direction[1],-direction[0]])
        edges.append((length,a,b,direction,normal))
    if not edges:return
    length,start,end,u,n=max(edges,key=lambda e:e[0])
    door_location = None
    if religious:
        candidates = []
        for edge in edges:
            span,a,b,direction,outward = edge
            if span < 2.2:
                continue
            midpoint = (a+b)*.5
            facing = Point(*(midpoint+outward*2.0))
            road = frontage.nearest(facing)
            distance = facing.distance(frontage.geometries[road]) if road is not None else 30.0
            ground_change = abs(float(elevation(*midpoint))-float(elevation(facing.x,facing.y)))
            score = min(span,8.0) - distance*.65 - ground_change*3.0
            candidates.append((score, edge, midpoint))
        if not candidates:
            return
        _, (length,start,end,u,n), door_location = max(candidates, key=lambda row: row[0])
        floor = float(elevation(*door_location)) + .08
        door_height = min(3.2, roof_floor-floor-.19)
        if door_height > 1.6:
            width = min(2.2, length*.55)
            kind = "MosqueDoor" if building == "mosque" or tags.get("religion") == "muslim" else "ChurchDoor"
            opening(tile,door_location,u,floor,width,door_height,kind,True)
            ledge = door_location + n*.03
            slab(tile,"Trim",ledge-u*(width*.58),ledge+u*(width*.58),floor-.20,floor,.52)
    if "bezistan" in name.lower() and name != "Brusa Bezistan":
        for span,a,b,u,n in edges:
            if span<6.0:
                continue
            for j in range(max(1,int(span/6.4))):
                count=max(1,int(span/6.4))
                front=a+(b-a)*(j+.5)/count
                outside=Point(*(front+n*1.3))
                if frontage.geometries[frontage.nearest(outside)].distance(outside)<5.5:
                    shop_front(tile,front,u,float(elevation(*front)),min(5.0,span/count-.35),True)
        return
    if name=="Brusa Bezistan":
        market_roof(poly,tile,roof_floor)
        for width,a,b,u,_ in edges:
            if width>4.4:
                slab(tile,"Trim",a,b,roof_floor-.36,roof_floor-.13,.21)
                opening(tile,(a+b)*.5,u,float(elevation(*((a+b)*.5)))+.06,min(1.76,width*.29),
                        3.0,"Door",True)
        return
    if not major and not civic_square.is_empty and poly.distance(civic_square) < 10:
        square_facing_wall(poly,tile,typical,roof_floor,edges)
    period, street_edge, distance = street_face(poly, edges) if central_frontage and not major else ("", None, 0.0)
    if period and building not in ("clock_tower","garage","garages","shed","roof","stadium"):
        if period_details(poly,tile,typical,roof_floor,edges,period,street_edge,distance,facade):
            return
    if facade in LARGE_MATERIALS:
        big_front(poly,tile,facade,typical,roof_floor,edges,street_edge if period == "habsburg" else None)
        return
    if building=="clock_tower":
        for width,a,b,u,n in edges:
            if width<2.25:
                continue
            center=(a+b)*.5+n*.04
            radius=min(.88,width*.26)
            oy=roof_floor-2.35
            faces=[]
            tex=[]
            for angle in np.linspace(0,2*np.pi,17)[:-1]:
                rim=angle+2*np.pi/16
                def point(phi):
                    q=center+u*np.cos(phi)*radius
                    return (q[0],oy+np.sin(phi)*radius,q[1])
                faces.extend(((center[0],oy,center[1]),point(rim),point(angle)))
                tex.extend(((.5,.5),(.5+.49*np.cos(rim),.5-.49*np.sin(rim)),
                            (.5+.49*np.cos(angle),.5-.49*np.sin(angle))))
            add(tile,"ClockDial",faces,tex)
            slab(tile,"Trim",a,b,roof_floor-.27,roof_floor+.05,.15)
        axis=np.arctan2(u[1],u[0])
        # Use the existing square footprint for the compact dark cap.
        center=np.asarray(poly.centroid.coords[0])
        cap=np.sqrt(poly.area)*.71
        tower(tile,"Lead",center,[(roof_floor-.08,cap),(roof_floor+1.05,.012)],4,axis+np.pi*.25)
        return
    if not major:
        if central_frontage and facade in ("Facade","Bazaar","Apartment","Brick","Commercial","Stone","PeriodFacade"):
            house_front(poly,tags,tile,facade,typical,roof_floor,edges, projecting_bay=period != "habsburg")
            return
        # Give the historic street frontage physical frames and selected
        # houses elsewhere a real entrance without remeshing every window.
        pick=int(abs(center[0]*661 + center[1]*293))%17
        if not historic_core and pick not in (0,1):return
        loc=(start+end)*.5
        y=float(elevation(*loc))
        if y+2>roof_floor:return
        opening(tile,loc,u,y+.065,min(1.25,length*.37),min(2.25,roof_floor-y-.20),
                "ShopGlass" if facade in ("Commercial","Bazaar") and length>3.4 else "Door",
                False,"DarkWood" if facade=="Bazaar" else "Trim")
        if historic_core and facade=="Bazaar" and length>4.0:
            slab(tile,"DarkWood",start+u*.18,end-u*.18,y+2.45,min(roof_floor,y+2.61),.56)
        return
    if facade=="CityHall":
        tri=np.asarray(poly.convex_hull.simplify(4.0,preserve_topology=True).exterior.coords)[:-1]
        # Select the three corners with the largest total separation.
        from itertools import combinations
        corners=max(combinations(tri,3),key=lambda pts:sum(np.linalg.norm(a-b) for a,b in combinations(pts,2)))
        center=np.mean(corners,axis=0)
        for corner in corners:
            p=corner*.86 + center*.14
            tower(tile,"CityHall",p,[(typical-1,3.7),(roof_floor+3.25,3.7)],4,np.pi*.25)
            tower(tile,"HallTrim",p,[(roof_floor+2.82,4.05),(roof_floor+3.31,4.05)],4,np.pi*.25)
            tower(tile,"Copper",p,[(roof_floor+3.31,4.04),(roof_floor+4.0,3.65)],4,np.pi*.25)
        tower(tile,"HallTrim",center,[(roof_floor-.3,7.9),(roof_floor+2.6,7.9)],6)
        tower(tile,"Copper",center,[(roof_floor+2.6,8.0),(roof_floor+4.5,6.7),(roof_floor+5.75,.03)],6)
        for length,a,b,u,n in edges:
            if length<3:continue
            for h in (1.1,5.0,11.85,18.75):
                slab(tile,"HallTrim",a,b,typical+h,typical+h+.18,.18 if h<17 else .52)
            facing_portal=(n[1]>.70 and np.linalg.norm((a+b)*.5-np.array([318.2,-70.0]))<12.8)
            if facing_portal:
                continue
            count=max(1,int(length/3.05))
            for index in range(count):
                loc=a+(b-a)*(index+.5)/count
                width=min(1.7,length/count*.62)
                for y,height in ((2.0,2.3),(6.1,4.42),(12.2,3.63)):
                    entrance=n[1]>.45 and length>15 and y==2.0 and abs(index-(count-1)*.5)<1.3
                    if entrance:
                        steps=float(elevation(*loc))
                        opening(tile,loc,u,steps+.23,width*1.15,3.75,"Door",True,"HallTrim")
                    else:
                        opening(tile,loc,u,typical+y,width,height,"HistoricGlass",True,"HallTrim")
        city_hall_portal(tile,typical,roof_floor)
        return
    if building=="mosque":
        large="Husrev" in name
        size=np.sqrt(poly.area)
        radius=np.clip(size*(.32 if large else .39),2.5,7.0)
        # Faceted lead dome above the prayer hall, with a stone transition drum.
        mid=np.array(poly.centroid.coords[0])
        if not poly.contains(Point(*mid)):
            mid=center
        if large:
            # The mapped prayer hall, entrance domes, and minaret are
            # represented by one exterior model rather than stacked OSM parts.
            mid=np.array([-32.22,-105.47])
            radius=7.78
            parapet=typical+19.1
            tower(tile,"Sacred",mid,[(roof_floor-.35,radius*1.25),(typical+17.5,radius*1.25),
                  (typical+18.1,radius*.94),(parapet,radius*.94)],8,np.pi*.125)
            for sx,sz,r in [(-46.5,-112.5,2.85),(-41.0,-114.7,2.78),
                            (-35.1,-118.0,2.80),(-29.7,-118.5,2.75),(-23.8,-119.9,2.69)]:
                cap=np.array([sx,sz])
                base=roof_floor-.12
                tower(tile,"Sacred",cap,[(base-.25,r*.95),(base+.72,r*.95)],10)
                profile=[(base+.72+np.sin(a)*r*.63,max(.014,np.cos(a)*r))
                         for a in np.linspace(0,np.pi/2,7)]
                tower(tile,"Lead",cap,profile,12)
        else:
            parapet=roof_floor+1.30
            tower(tile,"Sacred",mid,[(roof_floor-.3,radius*.96),(parapet,radius*.96)],12)
        dome=[(parapet+np.sin(a)*radius*(.84 if large else .83),max(.02,np.cos(a)*radius))
              for a in np.linspace(0,np.pi/2,10)]
        tower(tile,"Lead",mid,dome,20 if large else 16)
        tower(tile,"Metal",mid,[(dome[-1][0],.11),(dome[-1][0]+.95,.045)],8)
        candidates=sorted(edges,key=lambda e:np.linalg.norm((e[1]+e[2])*.5-mid),reverse=True)
        _,a,b,direction,n=candidates[1 if len(candidates)>1 else 0]
        minaret=np.array([-51.68,-106.99]) if large else a*.15+b*.85-n*.55
        y=float(elevation(*minaret))
        h=44.0 if large else np.clip(size*1.75,16,30)
        rad=1.12 if large else .66
        tower(tile,"Sacred",minaret,[(y-.5,rad*1.33),(y+1.6,rad*1.33),(y+2.7,rad),(y+h*.73,rad*.86),
              (y+h*.77,rad*1.25),(y+h*.79,rad*1.34),(y+h*.81,rad*1.34),
              (y+h*.83,rad*.59),(y+h*.91,rad*.55)],12)
        tower(tile,"Lead",minaret,[(y+h*.91,rad*.65),(y+h,0.01)],12)
        for length,a,b,u,_ in edges:
            if length<3.8:continue
            count=min(5,max(1,int(length/3.75)))
            for j in range(count):
                loc=a+(b-a)*(j+.5)/count
                if np.linalg.norm(loc-door_location)<2.2:
                    continue
                opening(tile,loc,u,typical+1.08,1.18,min(2.8,roof_floor-typical-1.3),"HistoricGlass",True)
        if large:
            for point in [(-48.6,-114.3),(-44.1,-118.1),(-39.1,-120.2),(-32.7,-122.6),(-27.1,-123.2),(-21.9,-124.0)]:
                y=float(elevation(*point))
                tower(tile,"Trim",point,[(y-.05,.46),(y+.26,.46),(y+.39,.34),(y+3.8,.29),
                                         (y+4.22,.46),(y+4.46,.48)],8)
        return
    if name == "Saborna crkva u Sarajevu":
        orthodox_cathedral(tile,typical,roof_floor,edges)
        return
    if name == "Crkva svetog Josipa":
        saint_joseph(tile,typical,roof_floor,edges)
        return
    cathedral=building=="cathedral"
    ends=sorted(edges,key=lambda e:e[4][1],reverse=True)
    length,a,b,direction,n=next((e for e in ends if e[0]>5),edges[0])
    loc=(a+b)*.5
    y=float(elevation(*loc))
    for offset in ((-length*.31,length*.31) if cathedral else (0,)):
        p=loc+direction*offset-n*(1.8 if cathedral else 1.0)
        h=43.2 if cathedral else max(roof_floor-y+4.0,12.0)
        radius=min(3.15,length*.23) if cathedral else min(1.65,length*.28)
        yaw=math.atan2(direction[1],direction[0])+np.pi*.25
        tower(tile,"Sacred",p,[(y-.9,radius),(y+h*.83,radius)],4,yaw)
        tower(tile,"Trim",p,[(y+h*.79,radius*1.05),(y+h*.83,radius*1.06)],4,yaw)
        tower(tile,"Lead",p,[(y+h*.83,radius*1.06),(y+h,.025)],4,yaw)
    if cathedral:
        disc(tile,"RoseGlass",loc,direction,y+6.45,1.82)
        for edge_length,a,b,axis,normal in edges:
            if edge_length>5.0:
                for fraction in (.18,.82):
                    buttress=a+(b-a)*fraction
                    floor=float(elevation(*buttress))
                    slab(tile,"Sacred",buttress-axis*.36,buttress+axis*.36,floor-.3,floor+2.8,.78)
                    slab(tile,"Trim",buttress-axis*.25,buttress+axis*.25,floor+2.8,floor+5.1,.36)
    entrance=loc.copy()
    for length,a,b,direction,_ in edges:
        if length>3.2:
            count=min(6,max(1,int(length/4.0)))
            for j in range(count):
                q=a+(b-a)*(j+.5)/count
                if np.linalg.norm(q-entrance)<1.75:
                    continue
                if np.linalg.norm(q-door_location) > 1.55:
                    opening(tile,q,direction,typical+3.5,1.16,3.38 if cathedral else 2.10,"StainedGlass",True)

def disc(tile, material, center, u, y, radius):
    n=np.array([u[1],-u[0]])
    center=center+n*.05
    def sample(theta):
        p=center+u*np.cos(theta)*radius
        return (p[0],y+np.sin(theta)*radius,p[1])
    positions=[]
    uv=[]
    for index in range(20):
        a,b=index*np.pi/10, (index+1)*np.pi/10
        positions.extend(((center[0],y,center[1]),sample(b),sample(a)))
        uv.extend(((.5,.5),(.5+.49*np.cos(b),.5-.49*np.sin(b)),(.5+.49*np.cos(a),.5-.49*np.sin(a))))
    add(tile,material,positions,uv)

def pitched_cap(tile, material, a,b,level,depth,rise):
    u=(b-a)/np.linalg.norm(b-a)
    n=np.array([u[1],-u[0]])
    a,b=a-u*.14,b+u*.14
    def at(p,y): return (p[0],y,p[1])
    front_a, front_b = a+n*depth, b+n*depth
    quad(tile, material, at(a,level+rise),at(b,level+rise),at(front_b,level),at(front_a,level))
    thickness = .045
    quad(tile, "DarkWood", at(front_a,level-thickness),at(front_b,level-thickness),
         at(b,level+rise-thickness),at(a,level+rise-thickness))
    quad(tile, material, at(a,level+rise-thickness),at(a,level+rise),
         at(front_a,level),at(front_a,level-thickness))
    quad(tile, material, at(front_b,level-thickness),at(front_b,level),
         at(b,level+rise),at(b,level+rise-thickness))
    quad(tile, "DarkWood", at(b,level+rise-thickness),at(b,level+rise),
         at(a,level+rise),at(a,level+rise-thickness))
    slab(tile,"DarkWood",a+n*depth,b+n*depth,level-.07,level+.02,.08)

def shop_front(tile, center, u, grade, width, bazaar, *, canopy=True, joinery="DarkWood"):
    n = np.array([u[1],-u[0]])
    wood = joinery if bazaar else "LedgeStone"
    pharmacy = not bazaar and int(abs(center[0]*17+center[1]*13))%5 == 0
    window = "BazaarDisplay" if bazaar else ("ApotekaDisplay" if pharmacy else "ArcadeDisplay")
    grade += .09
    a,b = center-u*width*.5, center+u*width*.5
    slab(tile,wood,a,b,grade-.24,grade+2.85,.15)
    front = center + n*.17
    door = min(width*.27, 1.48)
    opening(tile,front,u,grade,door,2.55,"Door",not bazaar,wood)
    for side in (-1,1):
        display = front+u*(width+door)*.24*side
        opening(tile,display,u,grade+.44,(width-door)*.37,1.73,window,not bazaar,wood)
    slab(tile,wood,a+n*.13,b+n*.13,grade+2.55,grade+2.82,.08)
    if pharmacy:
        opening(tile,front+n*.09,u,grade+2.63,min(width*.65,2.6),.16,"ApotekaSign",False,"LedgeStone")
    if canopy:
        pitched_cap(tile,"Awning" if bazaar else "Copper",a,b,grade+2.72,.78,.18)

def house_front(poly,tags,tile,facade,typical,roof_floor,edges, *, projecting_bay):
    if facade not in ("Facade","Bazaar","Apartment","Brick","Commercial","Stone","PeriodFacade"):
        return
    center=np.asarray(poly.representative_point().coords[0])
    center_distance=np.linalg.norm(center-np.array([60,-120]))
    seed=int(abs(center[0]*283 + center[1]*421))
    house=tags.get("building") in ("yes","house","residential","apartments","semidetached_house","detached","terrace") or facade=="Bazaar"
    if not house or center_distance>1050 or seed%6==0:
        return
    _,a,b,u,n=max(edges,key=lambda edge:edge[0]-abs(float(elevation(*edge[1])-elevation(*edge[2])))*.8)
    length=np.linalg.norm(b-a)
    center=(a+b)*.5
    grade=float(elevation(*center))
    if length<2.8 or roof_floor-grade<2.45:
        return
    a,b=a+u*.13,b-u*.13
    door_width = min(1.32, length*.30)
    door_floor = float(elevation(*center)) + .07
    surround = door_width*.5 + .29
    if facade in ("Bazaar","Commercial") and length > 4.6:
        shop_front(tile, center, u, grade, min(length-.35, 6.2), facade == "Bazaar")
    else:
        for left, right in ((a, center-u*surround),(center+u*surround,b)):
            slab(tile,"Plinth",left,right,min(grade-.46,typical-.52),grade+.54,.115)
        slab(tile,"Trim",center-u*surround,center+u*surround,door_floor-.15,door_floor+2.49,.11)
        opening(tile,center+n*.12,u,door_floor,door_width,2.20,"Door",False,"DarkWood")
    slab(tile,"DarkWood",a,b,roof_floor-.19,roof_floor-.035,.27 if facade in ("Bazaar","Facade") else .13)
    plausible_bay=projecting_bay and roof_floor-grade>4.8 and 3.8<length<27 and (seed%5<2 or "Svrzina" in tags.get("name",""))
    if plausible_bay:
        width=min(3.7,length*.54)
        left=center-u*width*.5
        right=center+u*width*.5
        lower=grade+min(2.69,(roof_floor-grade)*.48)
        upper=min(roof_floor-.3,lower+2.05)
        if upper-lower<1.3:
            return
        depth=.54+seed%3*.13
        slab(tile,"BayPlaster",left,right,lower,upper,depth)
        slab(tile,"DarkWood",left,right,lower-.13,lower+.06,depth+.074)
        slab(tile,"DarkWood",left,right,upper-.08,upper+.09,depth+.07)
        for c in (left,right):
            slab(tile,"DarkWood",c-u*.065,c+u*.065,lower,upper,depth+.025)
        for offset in (-width*.24,width*.24):
            opening(tile,center+n*depth+u*offset,u,lower+.23,min(.90,width*.38),
                    upper-lower-.45,"HistoricGlass",False,"DarkWood")
        pitched_cap(tile,"TileRoof",left,right,upper+.08,depth+.20,.23)
    elif facade=="Bazaar" and seed%3==0:
        width=min(length*.85,4.2)
        wall_y=grade+min(2.55,roof_floor-grade-.12)
        pitched_cap(tile,"Awning",center-u*width*.5,center+u*width*.5,wall_y,.75,.25)
    if seed%3==1 and length>4.5:
        for offset in (-length*.41,length*.41):
            pos=center+u*offset
            slab(tile,"DarkWood",pos-u*.055,pos+u*.055,grade+.63,roof_floor-.21,.10)

def city_hall_portal(tile, typical, roof_floor):
    start,end=np.array([330.6,-73.5]),np.array([305.9,-66.5])
    u=(end-start)/np.linalg.norm(end-start)
    normal=np.array([u[1],-u[0]])
    # Follow the slope along the entrance frontage. Each tread shares
    # its edges with the adjacent risers and starts above the plaza.
    frontage = np.linspace(start+u*.45, end-u*.45, 81)
    depths = np.array([3.20, 2.71, 2.22, 1.73, 1.24, 0.0])
    edges = frontage[None, :, :] + depths[:, None, None]*normal
    treads = []
    for i in range(len(depths)-1):
        samples = np.linspace(edges[i], edges[i+1], 9)
        height = elevation(*np.moveaxis(samples, -1, 0)).max(axis=0) + .075
        if treads:
            height = np.maximum(height, treads[-1]+.12)
        treads.append(height)
    def edge_xyz(edge, height):
        return np.column_stack((edge[:,0], height, edge[:,1]))
    for i, height in enumerate(treads):
        inner = edge_xyz(edges[i+1], height)
        outer = edge_xyz(edges[i], height)
        below = treads[i-1] if i else elevation(*edges[i].T)-.10
        lower = edge_xyz(edges[i], below)
        top_faces = np.stack((inner[:-1],inner[1:],outer[1:],inner[:-1],outer[1:],outer[:-1]),axis=1)
        risers = np.stack((lower[:-1],outer[:-1],outer[1:],lower[:-1],outer[1:],lower[1:]),axis=1)
        add(tile,"HallSteps",top_faces)
        add(tile,"HallSteps",risers)
        for j in (0,-1):
            a, b = outer[j].copy(), inner[j].copy()
            a[1], b[1] = elevation(a[0],a[2])-.12, elevation(b[0],b[2])-.12
            face = [a,outer[j],inner[j],b]
            quad(tile,"HallSteps",*(face[::-1] if j == 0 else face))
    front_base = edge_xyz(edges[0],elevation(*edges[0].T)-.10)
    back_base = edge_xyz(edges[-1],elevation(*edges[-1].T)-.12)
    add(tile,"HallSteps",np.stack((front_base[:-1],front_base[1:],back_base[1:],
                                   front_base[:-1],back_base[1:],back_base[:-1]),axis=1))
    rear = edge_xyz(edges[-1],treads[-1])
    add(tile,"HallSteps",np.stack((back_base[1:],rear[1:],rear[:-1],
                                   back_base[1:],rear[:-1],back_base[:-1]),axis=1))
    steps_x = (frontage-start) @ u
    def threshold(position):
        return float(np.interp((position-start) @ u, steps_x, treads[-1]))
    for height,thick,depth in ((typical+5.7,.22,1.06),
                              (typical+6.12,.18,1.08),(typical+12.65,.25,.77),
                              (roof_floor-.29,.33,.90),(roof_floor+.10,.19,.68)):
        slab(tile,"HallTrim",start,end,height,height+thick,depth)
    count=5
    length=np.linalg.norm(end-start)
    for index in range(count):
        m=start+u*((index+.5)*length/count)
        column=start+u*((index+.08)*length/count)+normal*.31
        for base in (threshold(column),typical+6.26):
            tower(tile,"HallTrim",column,[(base,.48),(base+.16,.48),(base+.28,.34),
                    (base+3.0,.30),(base+3.17,.41),(base+3.40,.49)],8)
        opening(tile,m+normal*.27,u,threshold(m)+.02,2.73,4.20,"Door",True,"HallTrim")
        opening(tile,m+normal*.29,u,typical+6.45,2.94,5.35,"HistoricGlass",True,"HallTrim")
        disc(tile,"HallMedallion",m+normal*.31,u,typical+13.86,.65)
        disc(tile,"HallMedallion",m+normal*.22,u,roof_floor-1.07,.40)
    for index in range(count+1):
        p=start+u*min(length-.21,max(.21,index*length/count+.10))
        slab(tile,"HallTrim",p-u*.28,p+u*.28,threshold(p)-.03,typical+12.93,.49)
    right=end-u*.27+normal*.31
    for base in (threshold(right),typical+6.26):
        tower(tile,"HallTrim",right,[(base,.43),(base+.24,.35),(base+3.08,.30),(base+3.40,.49)],8)
    for i in range(19):
        p=start+u*(i+.5)*length/19
        slab(tile,"HallTrim",p-u*.27,p+u*.27,roof_floor+.17,roof_floor+.79,.36)

def market_roof(poly,tile,roof_floor):
    rect=np.asarray(poly.minimum_rotated_rectangle.exterior.coords)[:4]
    edges=np.roll(rect,-1,axis=0)-rect
    l=np.linalg.norm(edges,axis=1)
    long=edges[np.argmax(l)]/max(l)
    short=long[[1,0]]*[-1,1]
    center=np.array(poly.centroid.coords[0])
    for i in (-1,0,1):
        for j in (-1,1):
            place=center+long*i*8.8+short*j*4.46
            tower(tile,"Sacred",place,[(roof_floor-.1,3.82),(roof_floor+.36,3.82)],10)
            profile=[(roof_floor+.36+np.sin(a)*2.80,max(np.cos(a)*3.9,.016))
                     for a in np.linspace(0,np.pi/2,8)]
            tower(tile,"Lead",place,profile,14)
    for j in (-1,1):
        place=center+long*j*13.6
        profile=[(roof_floor+.03+np.sin(a)*1.32,max(np.cos(a)*1.82,.014)) for a in np.linspace(0,np.pi/2,7)]
        tower(tile,"Lead",place,profile,10)

def orthodox_cathedral(tile, grade, roof, edges):
    for span,a,b,u,n in edges:
        if span < 4.8:
            continue
        slab(tile,"Trim",a,b,roof-.38,roof-.12,.24)
        count = max(1,round(span/4.6))
        for index in range(count):
            center = a+(b-a)*(index+.5)/count
            opening(tile,center,u,grade+5.3,1.19,3.55,"HistoricGlass",True,"Trim")
    for x,z,r,h in [(-346.1,-12.8,4.30,12.0),(-333.9,-24,2.31,3.95),
                    (-330.2,-8.4,2.31,3.95),(-356.1,-2.15,2.31,3.95),
                    (-359.9,-17.7,2.31,3.95)]:
        hub = np.array([x,z])
        cap = roof+h
        tower(tile,"Sacred",hub,[(roof-.08,r),(cap-.21,r),(cap,r*1.07)],12)
        tower(tile,"Copper",hub,[(cap,r*1.06),(cap+r*.29,r*1.15),(cap+r*.54,r*1.06),
              (cap+r*.81,r*.72),(cap+r*1.08,r*.29),(cap+r*1.24,.04)],16)
        top = cap+r*1.24
        tower(tile,"Metal",hub,[(top-.05,.053),(top+.72,.049)],6)
        a,b = hub+[-.26,0],hub+[.26,0]
        slab(tile,"Metal",a,b,top+.38,top+.47,.055)
    bell = np.array([-362.75,-8.91])
    angle = -.14
    u = np.array([np.cos(angle),np.sin(angle)])
    n = np.array([u[1],-u[0]])
    tower(tile,"Sacred",bell,[(roof-.16,4.12),(roof+5.9,4.12),
          (roof+6.3,3.61),(roof+14.7,3.61),(roof+15.06,3.84)],4,angle+np.pi/4)
    for side in (u,n,-u,-n):
        axis = np.array([-side[1],side[0]])
        opening(tile,bell+side*2.57,axis,roof+9.0,1.76,4.25,"HistoricGlass",True,"Trim")
    tower(tile,"Copper",bell,[(roof+15.06,3.83),(roof+16.65,3.56),(roof+18.46,2.17),
          (roof+20.0,1.29),(roof+22.1,1.01),(roof+23.0,.24),(roof+24.1,.045)],12)
    tower(tile,"Metal",bell,[(roof+24.0,.053),(roof+25.2,.049)],6)
    slab(tile,"Metal",bell-u*.38,bell+u*.38,roof+24.7,roof+24.82,.07)


def saint_joseph(tile, grade, roof, edges):
    for span,a,b,u,n in edges:
        if span < 4.9:
            continue
        count = max(1,round(span/5.0))
        for i in range(count):
            center = a+(b-a)*(i+.5)/count
            opening(tile,center,u,grade+4.3,1.03,2.98,"HistoricGlass",True,"Trim")
        slab(tile,"Trim",a,b,roof-.42,roof-.20,.23)
    fronts = [edge for edge in edges if edge[0] > 5.5]
    if fronts:
        _,a,b,u,n = min(fronts,key=lambda edge: (edge[1][1]+edge[2][1])*.5)
        center=(a+b)*.5
        for offset in (-1.26,0,1.26):
            opening(tile,center+u*offset,u,grade+5.88,.72,2.07,
                    "HistoricGlass",True,"LedgeStone")
        slab(tile,"Trim",a,b,grade+3.75,grade+3.90,.16)
    hub = np.array([-1817.9,113.8])
    y = max(roof-.63,grade+8)
    angle = -.16
    u = np.array([np.cos(angle),np.sin(angle)])
    n = np.array([u[1],-u[0]])
    tower(tile,"Sacred",hub,[(y,3.55),(grade+26,3.55),(grade+26.35,3.76)],4,angle+np.pi/4)
    for side in (n,u,-n,-u):
        opening(tile,hub+side*2.52,np.array([-side[1],side[0]]),grade+20.1,1.30,4.4,
                "HistoricGlass",True,"Trim")
    tower(tile,"Lead",hub,[(grade+26.35,3.73),(grade+30.3,.12)],4,angle+np.pi/4)
    tower(tile,"Metal",hub,[(grade+30.27,.052),(grade+31.35,.052)],6)
    slab(tile,"Metal",hub-u*.32,hub+u*.32,grade+30.85,grade+30.96,.06)


def stadium_terraces():
    stadiums = [
        ((-1626.35,-1778.66),(.3271,-.9450),55.0,37.8,17,"KosevoSeats"),
        ((-3429.15,1180.96),(-.2142,-.9768),56.4,38.8,14,"GrbavicaSeats"),
    ]
    for center, axis, length, width, rows, seat_material in stadiums:
        center = np.array(center)
        axis = np.array(axis)
        axis /= np.linalg.norm(axis)
        across = axis[::-1]*[1,-1]
        for normal, flank, depth, span in (
            (axis,-across,length,width),(-axis,across,length,width),
            (across,axis,width,length),(-across,-axis,width,length)):
            front = center+normal*depth
            grade = float(elevation(*center))
            for section in range(4):
                lo = -span+(2.0*span)*section/4+1.35
                hi = -span+(2.0*span)*(section+1)/4-1.35
                for start,end in zip(np.linspace(lo,hi,7)[:-1],np.linspace(lo,hi,7)[1:]):
                    a,b = front+flank*start,front+flank*end
                    tile = key(*((a+b)*.5))
                    local_grade = max(float(elevation(*a)),float(elevation(*b)),grade)
                    for row in range(rows):
                        p,q = a+row*.74*normal,b+row*.74*normal
                        ground = max(float(elevation(*p)),float(elevation(*q)),
                                     float(elevation(*(p+.74*normal))),float(elevation(*(q+.74*normal))))
                        top = max(ground+.045,local_grade+.16*(row+1))
                        low = min(float(elevation(*p)),float(elevation(*q)),
                                  float(elevation(*(p+.74*normal))),float(elevation(*(q+.74*normal))))-.18
                        slab(tile,"TerraceConcrete",p,q,low,top,.74)
                        slab(tile,seat_material,p+normal*.28,q+normal*.28,top-.025,top+.15,.28)
                # Each perimeter section stops at the open aisle.
                wall = front+normal*(rows*.74+1.75)
                a,b = wall+flank*lo,wall+flank*hi
                tile = key(*((a+b)*.5))
                ends = (float(elevation(*a)),float(elevation(*b)))
                top = max(*ends,grade+rows*.16)+2.65
                slab(tile,"StadiumWall",a,b,min(*ends)-.38,top,.65)
                slab(tile,"LedgeStone",a,b,top-.075,top+.12,.81)
                for post in (a,b):
                    tower(key(*post),"StadiumWall",post,[(float(elevation(*post))-.25,.49),(top+.27,.49)],4)
            for aisle in (-span*.5,0,span*.5):
                a = front+flank*(aisle-1.32)
                b = front+flank*(aisle+1.32)
                grade0 = max(grade,float(elevation(*a)),float(elevation(*b)))
                for step in range(rows*2):
                    p,q = a+normal*(step*.37),b+normal*(step*.37)
                    local = [float(elevation(*v)) for v in (p,q,p+normal*.37,q+normal*.37)]
                    top = max(max(local)+.028,grade0+.08*(step+1))
                    slab(key(*((p+q)*.5)),"TerraceConcrete",p,q,min(local)-.15,top,.37)
                back = rows*.74
                # Meet the upper tread from outside through the open gate.
                # Terrain at the gate can be below even the top spectator aisle.
                distances = np.linspace(back,back+13.0,27)
                rim_a,rim_b = a+distances[:,None]*normal,b+distances[:,None]*normal
                heights_a,heights_b = elevation(*rim_a.T),elevation(*rim_b.T)
                approach = top+(max(heights_a[-1],heights_b[-1])+.026-top)*(distances-back)/13.0
                ramp = np.maximum(approach,np.maximum(heights_a,heights_b)+.026)
                ramp[0] = top
                for i in range(len(distances)-1):
                    j = i+1
                    tile = key(*((rim_a[i]+rim_b[j])*.5))
                    h = lambda p,y: (p[0],y,p[1])
                    top_a,top_b = h(rim_a[i],ramp[i]),h(rim_b[i],ramp[i])
                    next_a,next_b = h(rim_a[j],ramp[j]),h(rim_b[j],ramp[j])
                    foot_a,foot_b = h(rim_a[i],heights_a[i]-.11),h(rim_b[i],heights_b[i]-.11)
                    next_foot_a,next_foot_b = h(rim_a[j],heights_a[j]-.11),h(rim_b[j],heights_b[j]-.11)
                    quad(tile,"TerraceConcrete",top_a,top_b,next_b,next_a)
                    quad(tile,"StadiumWall",foot_a,top_a,next_a,next_foot_a)
                    quad(tile,"StadiumWall",foot_b,next_foot_b,next_b,top_b)
        for side in (-1,1):
            goal = center+axis*side*(length-2.8)
            y = max(float(elevation(*(goal+across*d))) for d in (-3.6,3.6))+.03
            goal_tile = key(*goal)
            a,b = goal-across*3.66,goal+across*3.66
            for post in (a,b):
                tower(goal_tile,"GoalTimber",post,[(float(elevation(*post))-.14,.071),(y+2.46,.071)],4)
            slab(goal_tile,"GoalTimber",a,b,y+2.35,y+2.47,.14)


def street_furniture(roads, buildings, features, river_channel, source):
    from shapely.strtree import STRtree
    road_tree=STRtree([p for p,t in roads if t.get("highway") not in ("footway","pedestrian","steps","path")])
    structure_tree=STRtree([p for p,_ in buildings])
    water_tree = STRtree([river_channel, *(poly for poly, tags in features
                       if tags.get("natural") == "water" or tags.get("waterway") == "riverbank")])
    import json
    from shapely.geometry import Polygon
    park_shapes=[]
    for exterior,holes,t in json.loads(source.read_text()):
        if t.get("leisure") not in ("garden","park") and t.get("place")!="square":
            continue
        poly=Polygon(exterior,holes)
        if poly.is_valid and poly.area>120 and poly.distance(Point(30,-110))<6200:
            park_shapes.append(poly)
    plazas=[(154,-176),(194,-151),(152,-149),(321,-53),(287,-63),(-42,-91),
            (-299,-125),(-336,-116),(76,-66),(100,-84),(100,80),(136,98)]
    market_anchors = [(point, "stall") for point in (plazas[1], plazas[2], plazas[4], plazas[8], plazas[9])]
    anchors = market_anchors + [(point, None) for point in plazas]
    # Give selected pedestrian lanes a landmark at walking pace.
    lanes = [(line,t) for line,t in roads if t.get("highway") in ("footway","pedestrian")
             and t.get("bridge") in (None,"no") and t.get("tunnel") in (None,"no")
             and 25 < line.length < 220 and line.distance(Point(60,-110)) < 580]
    streets = []
    for line, _ in lanes:
        mid = np.asarray(line.interpolate(.5, normalized=True).coords[0])
        direction = np.asarray(line.interpolate(.57, normalized=True).coords[0]) - mid
        length = np.linalg.norm(direction)
        if length > .1:
            direction /= length
            offset = direction[::-1]*np.array([1,-1])
            streets.append((mid, offset))
    streets.sort(key=lambda item: (item[0][0], item[0][1]))
    lamps = []
    for mid, offset in streets:
        if any(np.linalg.norm(mid - prior) < 38 for prior in lamps):
            continue
        lamps.append(mid)
        anchors.append((tuple(mid + offset * 2.35), "lamp"))
    for park in park_shapes:
        boundary=park.exterior
        for slot in (.22,.56,.82):
            p=boundary.interpolate(slot,normalized=True)
            center=park.representative_point()
            delta=np.array([center.x-p.x,center.y-p.y])
            if np.linalg.norm(delta) < .01:
                continue
            q=np.array([p.x,p.y])+delta/np.linalg.norm(delta)*min(3.5,np.linalg.norm(delta)*.5)
            anchors.append((tuple(q), None))
    # Add occasional seating on quiet streets and approach roads.
    roadside = []
    for line, tags in roads:
        if (tags["highway"] not in ("residential","tertiary","living_street")
                or tags.get("bridge") not in (None,"no") or line.length < 45):
            continue
        p = np.asarray(line.interpolate(.5,normalized=True).coords[0])
        direction = np.asarray(line.interpolate(.54,normalized=True).coords[0])-p
        norm = np.linalg.norm(direction)
        if norm > .1:
            roadside.append((p,direction[::-1]*[1,-1]/norm))
    roadside_cells = set()
    for p, side in roadside:
        cell = tuple(np.floor(p/155).astype(int))
        if cell not in roadside_cells:
            roadside_cells.add(cell)
            anchors.append((tuple(p+side*6.5),"bench"))
    used=[]
    placed = {"bench": 0, "planter": 0, "lamp": 0, "stall": 0}
    wet_rejections = 0
    for index, (anchor, kind) in enumerate(anchors):
        if kind is None:
            kind = ("bench", "planter", "bench", "lamp", "bench")[index % 5]
        if kind == "stall" and placed["stall"] >= 3:
            continue
        radius = {"bench": 1.15, "planter": .45, "lamp": .32, "stall": 1.65}[kind]
        rng=np.random.default_rng(1413+index)
        for attempt in range(48 if kind == "stall" else 8):
            search = min(12.0, attempt*.4) if kind == "stall" else attempt*4.0/7.0
            pos = np.array(anchor) + rng.uniform(-search, search, 2)
            point=Point(*pos)
            if (structure_tree.query(point,predicate="dwithin",distance=radius+.35).size
                    or civic_square.distance(point) < radius+.15
                or road_tree.query(point,predicate="dwithin",distance=3.2+radius).size
                    or any(np.linalg.norm(pos-prior)<5.0 for prior in used)):
                continue
            if water_tree.query(point, predicate="dwithin", distance=radius + .55).size:
                wet_rejections += 1
                continue
            # Check the ground across the whole prop before placing it.
            samples = pos + np.array([[0,0],[1,0],[-1,0],[0,1],[0,-1]]) * radius
            grades = elevation(samples[:,0], samples[:,1])
            if np.ptp(grades) > (.38 if kind == "stall" else .53):
                continue
            if kind == "lamp" and index >= len(plazas) + len(market_anchors) and np.linalg.norm(pos-anchor) > 1.0:
                continue
            tile=key(*pos)
            ground=float(elevation(*pos))+.06
            angle=index*.831
            u=np.array([np.cos(angle),np.sin(angle)])
            n=np.array([u[1],-u[0]])
            if kind == "bench":
                left,right=pos-u*.94,pos+u*.94
                for slat in range(3):
                    offset=n*slat*.158
                    slab(tile,"DarkWood",left+offset,right+offset,ground+.43,ground+.52,.132)
                back=n*.43
                slab(tile,"DarkWood",left+back,right+back,ground+.69,ground+.82,.085)
                for side in (-1,1):
                    post=pos+u*side*.68
                    footing=np.array([post-u*.10,post+u*.10,post-u*.10+n*.43,post+u*.10+n*.43])
                    slab(tile,"Plinth",post-u*.1,post+u*.10,
                         float(elevation(*footing.T).min())-.12,ground+.44,.43)
                    slab(tile,"DarkWood",post-u*.035+back,post+u*.035+back,ground+.44,ground+.90,.080)
            elif kind == "planter":
                radius=.25+((index*13)%7)*.023
                tower(tile,"Terracotta",pos,[(ground-.30,radius*.65),(ground+.14,radius*.82),
                    (ground+.47,radius),(ground+.48,radius*1.06),(ground+.55,radius*1.09)],9)
                tower(tile,"PottedLeaves",pos,[(ground+.50,radius*.71),(ground+.72,radius*.95),
                    (ground+.94,radius*.62),(ground+1.10,.035)],8)
            elif kind == "lamp":
                tower(tile, "Plinth", pos, [(ground-.22,.22),(ground+.22,.22),(ground+.34,.13)], 8)
                tower(tile, "Metal", pos, [(ground+.30,.09),(ground+.83,.078),(ground+2.23,.042),
                      (ground+2.32,.11)], 8)
                tower(tile, "LanternGlass", pos, [(ground+2.32,.11),(ground+2.37,.16),
                      (ground+2.65,.19)], 6)
                tower(tile, "Metal", pos, [(ground+2.65,.21),(ground+2.81,.07),(ground+2.88,.023)], 6)
            else:
                back = -n*.55
                slab(tile, "DarkWood", pos-u*1.25+back, pos+u*1.25+back,
                     ground+.36, ground+.92, 1.10)
                for side in (-1, 1):
                    a = pos+u*1.16*side+back
                    footing = np.array([a-u*.07,a+u*.07,a-u*.07+n*.14,a+u*.07+n*.14])
                    slab(tile, "DarkWood", a-u*.07, a+u*.07,
                         float(elevation(*footing.T).min())-.12,ground+2.26,.14)
                pitched_cap(tile, "Awning", pos-u*1.25+back, pos+u*1.25+back,
                            ground+2.04, 1.35, .34)
                for shift in (-.65, .18, .65):
                    goods = pos + u*shift + n*.11
                    tower(tile, "Terracotta", goods,
                          [(ground+.92,.11),(ground+1.04,.14),(ground+1.16,.10)], 8)
            used.append(pos)
            placed[kind] += 1
            break
    print(f"Street props: {placed}. Candidates rejected near water: {wet_rejections}", flush=True)

LARGE_MATERIALS=("LargeLime","LargeStone","LargeOchre","LargeBrick")

def size_style(poly, tags, height):
    if tags.get("historic") or tags.get("building:part") or tags.get("building") in ("mosque","church","cathedral","stadium","clock_tower"):
        return None
    if tags.get("name") in ("Vijećnica","Brusa Bezistan","Gazi Husrev-begov bezistan"):
        return None
    if height<11.8 or poly.area<265:
        return None
    center=poly.representative_point()
    seed=int(abs(center.x*1229.0 + center.y*613.0))
    return LARGE_MATERIALS[seed%4]

def big_front(poly,tile,facade,typical,roof_floor,edges,balcony_edge=None):
    center=np.asarray(poly.representative_point().coords[0])
    salt=int(abs(center[0]*1229+center[1]*613))%4
    up_material="LedgeStone" if salt!=2 else "LedgeWood"
    candidates=[]
    for length,a,b,u,n in edges:
        if length<4.8:
            continue
        coords=(a+b)*.5
        space=coords+n*1.35
        blocked=large_neighbors.query(Point(*space),predicate="dwithin",distance=.47)
        blocks=sum(large_plots[i] is not poly for i in blocked)
        candidates.append((length,blocks,a,b,u,n))
    if not candidates:
        return
    clear=sorted(candidates,key=lambda edge:(edge[1],-edge[0]))
    for length,blocked,a,b,u,n in clear:
        if blocked:
            slab(tile,"LedgeStone",a+u*.10,b-u*.10,roof_floor-.25,roof_floor-.07,.14)
            continue
        front=LineString([a+n*.98,b+n*.98])
        if any(large_plots[j] is not poly for j in large_neighbors.query(front,predicate="intersects")):
            slab(tile,"LedgeStone",a+u*.12,b-u*.12,roof_floor-.22,roof_floor-.06,.16)
            continue
        floor=typical+3.45
        main_front = a is clear[0][2] and length > 6
        depth=.80 if salt in (0,2) else .58
        mid = (a+b)*.5
        base_runs = ((a, mid-u*2.65),(mid+u*2.65,b)) if main_front else ((a,b),)
        for left,right in base_runs:
            slab(tile,"LedgeStone",left+u*.08,right-u*.08,min(float(elevation(*left)),float(elevation(*right)))-.45,
                 min(floor-.50,max(float(elevation(*left)),float(elevation(*right)))+.76),.19)
        if balcony_edge is None or a is not balcony_edge[1]:
            slab(tile,up_material,a+u*.10,b-u*.10,floor,floor+.23,depth if balcony_edge is None else .22)
        slab(tile,"LedgeStone",a+u*.08,b-u*.08,roof_floor-.49,roof_floor-.23,.52)
        slab(tile,"LedgeStone",a+u*.14,b-u*.14,roof_floor-.19,roof_floor+.36,.29)
        railing = "DarkWood" if salt in (0,2) else "Metal"
        count=min(5,max(1,int(length/7.5)))
        for j in range(count):
            p=a+(b-a)*(j+.5)/count
            width=min(2.45,length/count*.61)
            if balcony_edge is None and (j+salt)%3==0 and roof_floor-floor>5.0:
                balcony=min(roof_floor-2.11,floor+2.92)
                x,y=p-u*width*.5,p+u*width*.5
                slab(tile,up_material,x,y,balcony-.20,balcony,1.05)
                rail_a,rail_b=x+n*.93,y+n*.93
                slab(tile,railing,rail_a,rail_b,balcony+.74,balcony+.82,.079)
                for f in (0.08,.5,.92):
                    bar=rail_a+(rail_b-rail_a)*f
                    slab(tile,railing,bar-u*.03,bar+u*.03,balcony+.005,balcony+.76,.065)
                slab(tile,"LedgeStone",x-u*.05,x+u*.21,balcony-.69,balcony-.19,.47)
                slab(tile,"LedgeStone",y-u*.21,y+u*.05,balcony-.69,balcony-.19,.47)
        for fraction in (.10,.90):
            c=a+(b-a)*fraction
            slab(tile,"LedgeStone",c-u*.12,c+u*.12,floor+.25,roof_floor-.50,.21)
    length,blocked,a,b,u,n=clear[0]
    if blocked:
        return
    center=(a+b)*.5
    ground=float(elevation(*center))
    if roof_floor-ground>3.9 and length>6:
        shop_front(tile, center, u, ground, min(5.3,length-.45), False)
