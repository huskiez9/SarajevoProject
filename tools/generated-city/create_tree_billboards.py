"""Draw full-height pixel tree billboards with bark and flared root bases."""
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw

OUTPUT = Path(__file__).resolve().parents[2] / "city" / "civic"
PALETTES = {
    "canopy": ("#273629","#34452d","#485737","#526342","#647449","#788654","#8a945e"),
    "poplar": ("#293527","#36432d","#465432","#566439","#697645","#7b864b","#949956"),
    "fir": ("#263328","#2f4030","#3c4e35","#4a5b3c","#5a6b42","#6c7b4b","#808951"),
}


def draw_tree(species, width, clusters):
    rng = Random(species)
    height = 160
    mid = width // 2
    image = Image.new("RGBA", (width, height))
    draw = ImageDraw.Draw(image)
    # The trunk and irregular ground-contact roots live on the same flat
    # sprite as the crown. Broad flat tones keep the base visibly pixel art.
    draw.polygon([(mid-7,159),(mid-4,154),(mid-3,145),(mid-3,106),
                  (mid-2,55),(mid+2,62),(mid+3,119),(mid+4,149),
                  (mid+5,156),(mid+9,159)], fill="#4b3d31")
    draw.polygon([(mid-5,158),(mid-2,152),(mid-2,118),(mid-1,78),(mid+1,93),
                  (mid+1,143),(mid+3,157),(mid+3,159)], fill="#67543d")
    draw.line([(mid-3,157),(mid-1,151),(mid-1,130),(mid,115)],
              fill="#816c4e",width=1)
    draw.point((mid+6,158),fill="#584837")
    for branch in (-1,1):
        for y in (81,105,117):
            end = (mid+branch*rng.randint(width//9,width//5),y-rng.randint(12,26))
            draw.line([(mid,y),(mid+branch*5,y-12),end],fill="#4a3d2f",width=3)
            draw.line([(mid+branch*4,y-14),end],fill="#725a40")
    root_rng = Random(species + "_root")
    for _ in range(38):
        x = mid+root_rng.randint(-4,4)
        y = root_rng.randint(108,159)
        if image.getpixel((x,y))[3]:
            draw.point((x,y),fill=root_rng.choice(("#514434","#6c583e","#766249")))
    palette=PALETTES[species]
    # Build the silhouette from overlapping clusters, then catch light on
    # smaller leaf and needle groups within each cluster.
    for x,y,rx,ry in clusters:
        for _ in range(int(rx*ry*.44)):
            u,v = rng.uniform(-1,1),rng.uniform(-1,1)
            if u*u+v*v>.98:
                continue
            a,b=round(x+u*rx),round(y+v*ry)
            size=rng.choice((1,1,2,2,3,4))
            light=max(0,min(len(palette)-1,int((1-v)*2.05 + (1-u)*.75)+rng.randrange(-2,2)))
            if species=="fir":
                draw.line((a-size,b+size//2,a+size,b),fill=palette[light],width=2)
            else:
                draw.polygon(((a-size,b),(a-1,b-size),(a+size,b-1),(a+1,b+size)),fill=palette[light])
    image.save(OUTPUT/f"{species}_tree.png")


draw_tree("canopy",132,[(38,88,27,26),(83,92,33,27),(67,68,46,29),(38,56,28,29),
                       (95,55,27,25),(61,43,34,29),(68,32,25,23),(43,78,21,17),(84,72,22,19)])
draw_tree("poplar",72,[(36,104,22,22),(37,83,27,25),(36,62,24,28),(37,40,20,26),
                      (35,25,15,22),(30,52,16,25),(43,63,15,22)])
draw_tree("fir",100,[(50,112,43,20),(50,94,34,18),(50,76,30,18),(50,62,24,17),
                    (50,48,20,16),(50,34,14,15),(50,22,9,13),(50,13,5,11)])
