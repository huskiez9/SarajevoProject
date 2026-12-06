"""Draw the pixel-art wildlife, shop displays and river masonry."""
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw, ImageFont
import numpy as np

CITY = Path(__file__).resolve().parents[2] / "city"
TEXTURES = CITY / "retro_textures"


def cats():
    colors = [
        ("#303039", "#494b53", "#64666a"),
        ("#754728", "#a9693a", "#bd8550"),
        ("#695c4c", "#a89a82", "#beb098"),
        ("#51473c", "#776a57", "#96846b"),
    ]
    width, height = 16, 12
    sheet = Image.new("RGBA", (width*4, height*len(colors)))
    feet_by_frame = ((5,7,10,12),(3,7,10,13),(5,6,10,11),(6,8,9,12))
    for row,(shade,fur,light) in enumerate(colors):
        for frame, feet in enumerate(feet_by_frame):
            image = Image.new("RGBA", (width,height))
            draw = ImageDraw.Draw(image)
            tail = (3,2,3,4)[frame]
            draw.line([(6,7),(3,6),(1,tail+1),(1,tail)],fill=shade,width=2)
            for anchor,foot in zip((5,6,10,11),feet):
                draw.line([(anchor,8),(foot,11)],fill=shade)
            draw.polygon(((4,6),(7,5),(10,6),(11,5),(13,5),(14,6),
                          (14,8),(12,9),(5,9),(4,8)),fill=shade)
            draw.polygon(((5,6),(8,6),(10,7),(11,6),(13,6),(13,7),
                          (11,8),(6,8),(5,7)),fill=fur)
            draw.polygon(((10,6),(10,4),(11,5),(12,5),(13,3),(13,5),(14,6),
                          (15,7),(14,8),(12,8),(11,7)),fill=fur)
            draw.point((10,4),fill=shade)
            draw.point((13,3),fill=shade)
            draw.line((6,6,8,6),fill=light)
            if row in (1,3):
                draw.point((7,7),fill=shade)
                draw.point((9,7),fill=shade)
            sheet.alpha_composite(image,(frame*width,row*height))
    sheet.save(CITY/"civic/cats.png")


def pigeons():
    sheet=Image.new("RGBA",(28*6,22))
    for frame in range(6):
        image=Image.new("RGBA",(28,22))
        draw=ImageDraw.Draw(image)
        y=1 if frame==1 else 0
        if frame<2:
            draw.line([(12,16),(12+frame,20),(15+frame,20)],fill="#a06a69",width=1)
            draw.line([(17,16),(17-frame,20),(19-frame,20)],fill="#a06a69",width=1)
        draw.polygon([(1,12+y),(12,11+y),(13,17+y),(4,16+y)],fill="#3a444e")
        draw.ellipse((7,9+y,23,18+y),fill="#727b85")
        draw.ellipse((16,6+y,23,14+y),fill="#406062")
        draw.ellipse((19,4+y,25,10+y),fill="#65727d")
        draw.point((23,6+y),fill="#e0a164")
        draw.line((24,8+y,27,9+y),fill="#c1b2a0")
        bend=[0,0,1,9,19,9][frame]
        if frame>=2:
            draw.polygon([(9,14),(7,bend),(11,bend),(16,8 if bend<9 else 16),(20,14)],fill="#9da4aa")
            draw.line((9,bend,14,13),fill="#434953",width=2)
        else:
            draw.ellipse((8,10+y,20,16+y),fill="#919aa4")
            draw.line((12,11+y,15,15+y),fill="#434953",width=2)
            draw.line((15,11+y,18,14+y),fill="#505661",width=1)
        sheet.alpha_composite(image,(frame*28,0))
    pixels = Image.new("RGBA", (14*6,11))
    for frame in range(6):
        image = sheet.crop((frame*28,0,(frame+1)*28,22))
        image = image.resize((14,11), Image.Resampling.NEAREST)
        offset = 11-image.getbbox()[3] if frame < 2 else 0
        pixels.alpha_composite(image,(frame*14,offset))
    pixels.save(CITY/"civic/pigeons.png")


def windows():
    for bazaar in (True,False):
        rng=Random(71+bazaar)
        im=Image.new("RGB",(112,104),"#39281f" if bazaar else "#273238")
        d=ImageDraw.Draw(im)
        for y in (42,77,99):
            d.rectangle((3,y,108,y+3),fill="#805737")
        if bazaar:
            for i in range(5):
                x=6+i*14
                color=["#975746","#a27239","#446965"][i%3]
                d.rectangle((x,4,x+11,36),fill=color)
                for inset in (1,3):
                    d.rectangle((x+inset,6+inset,x+11-inset,34-inset),outline="#dcb57b")
                d.polygon([(x+3,20),(x+5,14),(x+8,20),(x+5,26)],fill="#e3c283")
            for y in (40,75):
                for x in range(9,109,14):
                    w=rng.randrange(3,6)
                    d.ellipse((x-w,y-14,x+w,y),fill=rng.choice(["#b47641","#8d4d32","#b09450"]))
                    d.rectangle((x-2,y-16,x+2,y-12),fill="#ddb17a")
                    d.arc((x-w+1,y-12,x+w-1,y-1),30,225,fill="#eed199")
        else:
            d.rectangle((8,10,103,83),fill="#455356")
            for x,col in ((14,"#475e65"),(42,"#8c473d"),(76,"#7d7651")):
                d.polygon([(x,28),(x+8,23),(x+19,23),(x+27,28),(x+24,52),(x+20,45),(x+20,81),
                           (x+7,81),(x+7,45),(x+3,52)],fill=col)
                d.line((x+13,24,x+13,78),fill="#c8af87")
            for x in (3,54,108):
                d.rectangle((x,3,x+2,100),fill="#b5a17a")
            d.line((12,8,36,34),fill="#a3aba0",width=2)
            d.line((63,8,87,34),fill="#a3aba0",width=2)
        d.rectangle((0,0,111,103),outline="#bd9570",width=3)
        im.save(TEXTURES/("bazaar_display.png" if bazaar else "arcade_display.png"))


def masonry():
    rng=np.random.default_rng(1723)
    size=144
    count=12
    y,x=np.mgrid[:size,:size]
    best=np.full((size,size),np.inf)
    second=best.copy()
    tint=np.zeros_like(best)
    for row in range(count):
        for col in range(count):
            cx=(col+.5*(row%2)+rng.uniform(-.3,.3))*size/count
            cy=(row+rng.uniform(-.30,.30))*size/count
            dx=(x-cx+size/2)%size-size/2
            dy=(y-cy+size/2)%size-size/2
            distance=dx*dx*.75+dy*dy
            better=distance<best
            second=np.where(better,best,np.minimum(second,distance))
            best=np.minimum(best,distance)
            tint=np.where(better,rng.uniform(-39,37),tint)
    mortar=(second-best)<(10+rng.uniform(0,7,(size,size)))
    shade=tint+rng.uniform(-13,13,(size,size))-13*(y%3==0)
    stone=np.array([165,157,138])+shade[:,:,None]
    stone[mortar]=np.array([103,100,90])+rng.uniform(-14,14,(mortar.sum(),1))
    Image.fromarray(np.uint8(np.clip(stone,0,255))).save(TEXTURES/"miljacka_fieldstone.png")


def venue_materials():
    rng = np.random.default_rng(711)
    for filename, color in (
        ("terrace_concrete", (151,147,134)),
        ("terrace_kosevo", (137,96,88)),
        ("terrace_grbavica", (83,112,140)),
        ("terrace_roof", (96,115,113)),
    ):
        y, x = np.mgrid[:96,:96]
        noise = rng.normal(0, 5, x.shape)+rng.normal(0, 3, (12,12)).repeat(8,0).repeat(8,1)
        if filename == "terrace_roof":
            noise -= 22 * ((x%16)==0)
        else:
            noise -= 9 * ((x%48==0)|(y%32==0))
            noise += 6*np.sin(2*np.pi*y/96)
        texture = np.asarray(color)[None,None,:] + noise[:,:,None]
        Image.fromarray(np.uint8(np.clip(texture,0,255))).save(TEXTURES/(filename+".png"))


def pharmacy_display():
    image = Image.new("RGB",(112,104),"#334545")
    draw = ImageDraw.Draw(image)
    rng = Random(32)
    for y in (27,51,76,97):
        for x in range(9,104,11):
            h = rng.randint(9,16)
            draw.rectangle((x,y-h,x+6,y), fill=rng.choice(("#b1a280","#8a5b39","#c0bcb1","#629681")))
            draw.line((x+1,y-4,x+5,y-4), fill="#d8c8a6")
            draw.rectangle((x+1,y-h-2,x+5,y-h), fill="#423a33")
        draw.line((2,y+2,109,y+2),fill="#976747",width=3)
    draw.rectangle((0,0,111,103),outline="#a0926f",width=3)
    image.save(TEXTURES/"apoteka_display.png")
    sign=Image.new("RGB",(112,24),"#344744")
    draw=ImageDraw.Draw(sign)
    draw.rectangle((1,1,110,22),outline="#b6a27b")
    draw.text((56,12),"APOTEKA",font=ImageFont.load_default(),anchor="mm",fill="#f4dfbb")
    draw.rectangle((12,10,20,12),fill="#bbc598")
    draw.rectangle((15,7,17,15),fill="#bbc598")
    sign.save(TEXTURES/"apoteka_sign.png")


def exterior_materials():
    rng = np.random.default_rng(264)
    y, x = np.mgrid[:96, :96]
    grain = rng.normal(0, 2.6, x.shape)
    seams = x % 24
    boards = (7 * np.sin(x * np.pi / 6 + np.sin(y * np.pi / 24))
              + 4 * np.cos(x * np.pi / 3 - y * np.pi / 24))
    boards += rng.uniform(-8, 9, 4)[x // 24]
    boards -= 22 * (seams < 2)
    boards += 9 * (seams == 2)
    for name, color, detail in (
        ("bazaar_oak", (103, 70, 45), boards + grain),
        ("bazaar_green", (78, 100, 80), boards * .68 + grain),
        ("iron_rail", (59, 60, 57), grain + 5 * np.cos((x+y) * np.pi / 16)),
        ("ac_enamel", (176, 174, 160), grain + 4 * np.cos(y * np.pi / 24)),
    ):
        rgb = np.asarray(color)[None, None, :] + detail[:, :, None]
        Image.fromarray(np.uint8(np.clip(rgb, 0, 255))).save(TEXTURES / (name + ".png"))


def square_and_stucco_materials():
    rng = np.random.default_rng(490)
    y, x = np.mgrid[:144, :144]
    grain = rng.normal(0, 2.6, x.shape)
    band = y // 24
    offset_x = (x + band % 2 * 18) % 144
    joint_x, joint_y = offset_x % 36, y % 24
    slab_tints = np.array([[-7, 1, 5, -1], [1, -4, -8, 4], [3, 8, -2, -4],
                           [-3, -8, 2, 7], [-1, 4, -3, -7], [6, 0, -5, 1]])
    pavers = (grain + slab_tints[band, offset_x//36] - 26*((joint_x < 2)|(joint_y < 2))
              + 8*((joint_x == 2)|(joint_y == 2)))
    aged = grain*1.24 + rng.uniform(-6,6,(12,12)).repeat(12,0).repeat(12,1)
    for name, color, detail in (
        ("square_stone", (145,147,144), pavers),
        ("slate_paving", (73,77,77), grain+2*np.sin((x+y)*np.pi/24)),
        ("aged_stucco", (143,146,145), aged),
    ):
        rgb = np.asarray(color)[None,None,:] + detail[:,:,None]
        Image.fromarray(np.uint8(np.clip(rgb,0,255))).save(TEXTURES / (name+".png"))

    image = Image.new("RGBA", (96, 96))
    draw = ImageDraw.Draw(image)
    draw.rectangle((27,17,68,82),fill="#474849")
    draw.rectangle((28,15,65,79),fill="#92918c")
    draw.rectangle((32,20,62,76),fill="#595853")
    draw.rectangle((34,22,60,75),fill="#343e47")
    draw.polygon(((35,24),(44,24),(43,72),(35,72)),fill="#4c555e")
    draw.polygon(((53,24),(59,24),(59,51),(53,58)),fill="#5b6470")
    draw.rectangle((46,21,49,76),fill="#7a7770")
    draw.rectangle((33,43,61,46),fill="#7f7c74")
    draw.rectangle((26,15,67,19),fill="#aaa89f")
    draw.rectangle((29,12,65,16),fill="#92908b")
    draw.rectangle((25,78,70,83),fill="#9a9991")
    draw.line((25,83,70,83),fill="#535655",width=2)
    image.save(TEXTURES / "period_sash.png")


if __name__ == "__main__":
    cats()
    pigeons()
    windows()
    masonry()
    venue_materials()
    pharmacy_display()
    exterior_materials()
    square_and_stucco_materials()
