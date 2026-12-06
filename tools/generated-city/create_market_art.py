"""Draw the market prints, fictional supporter markings and royal shield."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parents[2] / "city" / "civic"
FONT = ImageFont.load_default()


def shield():
    art = Image.new("RGBA", (48, 64))
    pen = ImageDraw.Draw(art)
    outline = [(2,2),(45,2),(45,23),(43,34),(39,44),(34,52),(24,62),
               (14,52),(9,44),(5,34),(2,23)]
    field = [(4,4),(43,4),(43,23),(41,34),(37,44),(32,52),(24,59),
             (16,52),(11,44),(7,34),(4,23)]
    pen.polygon(outline, fill="#c6a343")
    pen.polygon(field, fill="#234881")
    sash = Image.new("RGBA", art.size)
    ImageDraw.Draw(sash).polygon([(1,9),(1,1),(47,41),(47,53)], fill="#f4eddb")
    mask = Image.new("L", art.size)
    ImageDraw.Draw(mask).polygon(field, fill=255)
    art.paste(sash, (0,0), Image.composite(sash.getchannel("A"), Image.new("L", art.size), mask))
    lily = ("...#...","..###..","#.###.#","##.#.##",".#####.","..###..","...#...")
    for x,y in [(18,6),(29,12),(38,20),(9,24),(17,33),(26,42)]:
        for row, line in enumerate(lily):
            for col, value in enumerate(line):
                if value == "#":
                    pen.point((x+col-3,y+row), fill="#f2ca62")
    art.save(OUT/"tvrtko_shield.png")


def market_print(name, sky, hills, roof, water):
    art = Image.new("RGB", (48, 36), sky)
    pen = ImageDraw.Draw(art)
    pen.polygon([(0,18),(10,10),(17,15),(25,7),(36,12),(47,7),(47,27),(0,27)], fill=hills)
    for i in range(7):
        x = i*7-1
        y = 20 + (i*3)%7
        pen.rectangle((x,y,x+6,y+5), fill="#dec9a0")
        pen.polygon([(x-1,y),(x+3,y-3),(x+7,y)],fill=roof)
        pen.point((x+4,y+3),fill="#544a47")
    pen.polygon([(0,32),(14,28),(24,30),(34,26),(47,28),(47,35),(0,35)],fill=water)
    pen.line((0,33,15,30,24,32,34,28,46,29),fill="#a4c3bd")
    art.save(OUT/f"{name}.png")


def tag(name, dark, light, letter, title):
    art = Image.new("RGBA", (88, 40))
    pen = ImageDraw.Draw(art)
    pen.ellipse((5,5,34,34), fill=dark, outline=light, width=2)
    pen.text((13,10),letter, font=FONT, fill=light, stroke_width=1)
    pen.rectangle((35,12,83,29), fill=dark)
    pen.text((40,13),title, font=FONT, fill=light)
    art.save(OUT/f"{name}.png")


if __name__ == "__main__":
    shield()
    market_print("print_river","#bbc9d4","#59795f","#985e4c","#658b96")
    market_print("print_roofs","#d5c5a7","#718363","#9b654b","#587b79")
    market_print("print_dusk","#777d9b","#465e66","#755363","#4a687f")
    tag("tag_kolosijek","#365878","#ded9c7","V","VIJENAC")
    tag("tag_bedem","#773d48","#ded9c7","Z","SMJENA")
