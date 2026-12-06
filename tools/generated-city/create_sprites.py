"""Draw original pixel-art vegetation and the historic Republic flag."""
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw

OUTPUT = Path(__file__).resolve().parents[2] / "city" / "civic"
OUTPUT.mkdir(exist_ok=True)


def foliage(name, lobes, palette, size=(64, 64)):
    image = Image.new("RGBA", size)
    draw = ImageDraw.Draw(image)
    rng = Random(name)
    for x, y, rx, ry in lobes:
        draw.ellipse((x-rx, y-ry, x+rx, y+ry), fill=palette[0])
        for _ in range(rx*ry//3):
            u, v = rng.uniform(-.97,.97), rng.uniform(-.97,.97)
            if u*u+v*v > .89:
                continue
            cx, cy = round(x+u*rx), round(y+v*ry)
            shade = min(len(palette)-1, max(0, int((1-v)*1.2)+rng.randrange(-1,2)))
            draw.polygon([(cx-2,cy), (cx,cy-2), (cx+2,cy-1), (cx+1,cy+1)], fill=palette[shade])
    image.save(OUTPUT / f"{name}.png")


foliage("canopy", [(17,37,14,14),(43,39,18,15),(29,40,22,18),(22,23,17,17),
                   (41,25,18,17),(32,13,15,12)],
        ["#394529","#526338","#647145","#829253"])
foliage("poplar", [(32,44,12,15),(30,31,15,16),(33,18,12,13),(31,10,7,9)],
        ["#3d4827","#526338","#6f7f41","#87954e"])
foliage("shrub", [(15,42,13,14),(44,40,16,17),(31,39,20,20),(30,25,15,14)],
        ["#3e4c29","#576739","#74814b","#909e5a"])

rng = Random(19)
image = Image.new("RGBA", (40,32))
draw = ImageDraw.Draw(image)
for _ in range(26):
    root = rng.randrange(6,35)
    height = rng.randrange(7,31)
    end = root + rng.randrange(-7,8)
    draw.polygon([(root-1,31),(end,31-height),(root+2,31)], fill=rng.choice(
        ["#5e6b36","#738041","#85884d","#9b9859","#546235"]))
image.save(OUTPUT / "grass_tuft.png")

image = Image.new("RGBA", (32,48))
draw = ImageDraw.Draw(image)
for x,y in [(11,16),(20,7),(23,24)]:
    draw.line([(16,47),(17,34),(x,y+5)], fill="#596c34", width=2)
    draw.polygon([(17,39),(6,28),(12,29),(18,34)], fill="#82914a")
    draw.polygon([(x,y+6),(x-7,y+1),(x-6,y-3),(x-2,y),(x,y-6),
                  (x+2,y),(x+6,y-3),(x+7,y+1)], fill="#dca837")
    draw.line([(x-4,y),(x,y+4),(x+4,y)], fill="#ffdb60", width=2)
image.save(OUTPUT / "gold_lily.png")


flag = Image.new("RGB", (96, 48), "#f5f2e7")
draw = ImageDraw.Draw(flag)
gold = "#f8be25"
shield = [(34,6),(61,6),(61,20),(60,26),(58,31),(55,36),(51,40),
          (48,42),(44,40),(40,36),(37,31),(35,26),(34,20)]
inner = [(35,7),(60,7),(60,20),(59,26),(57,31),(54,36),(50,39),
         (48,40),(45,39),(41,36),(38,31),(36,26),(35,20)]
draw.polygon(shield, fill=gold)
draw.polygon(inner, fill="#073884")
draw.polygon([(37,9),(40,9),(56,29),(54,32),(37,11)], fill="#fbf8ee")
lily = (
    "..#..",
    "..#..",
    "#.#.#",
    "#####",
    ".###.",
    "..#..",
)
for x, y in [(48,10),(55,10),(55,18),(40,19),(44,25),(48,30)]:
    for dy, row in enumerate(lily):
        for dx, pixel in enumerate(row):
            if pixel == "#":
                draw.point((x + dx - 2, y + dy), fill=gold)
flag.save(OUTPUT / "republic_flag.png")

image = Image.new("RGBA", (48,64))
draw = ImageDraw.Draw(image)
rng = Random(30)
for y, radius in [(30,10),(42,15),(55,21)]:
    points = [(24,y-29),(24-radius,y-3),(21-radius,y+2),(24,y-1),
              (25+radius,y+2),(24+radius,y-3)]
    draw.polygon(points,fill="#445333")
    for _ in range(85):
        px, py = rng.randrange(24-radius,25+radius), rng.randrange(max(1,y-25),y+1)
        if image.getpixel((px,py))[3] and px < 27+int((y-py)*.12):
            draw.line((px,py,px+1,py-1),fill=rng.choice(["#546940","#617747","#75894c"]))
image.save(OUTPUT / "fir.png")
