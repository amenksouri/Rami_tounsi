"""Generates every card face, the card back and the app icon (original artwork).
Usage: python tools/make_art.py [big]   big = only the large-index phone cards
           (needs Pillow and a serif TTF, see FONT)"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "cards")
FONT = os.environ.get("CARD_FONT", "C:/Windows/Fonts/georgiab.ttf")
W, H, S = 500, 700, 3
RED, BLACK = (190, 22, 34), (24, 24, 30)
GOLD, BLUE, CREAM, SKIN = (226, 172, 58), (30, 66, 130), (253, 251, 244), (240, 203, 168)
INK = (26, 22, 30)
SUITS = "shdc"  # spades hearts diamonds clubs
COL = {"s": BLACK, "h": RED, "d": RED, "c": BLACK}

def bez(p0, p1, p2, p3, n=24):
    r = []
    for i in range(n + 1):
        t = i / n; u = 1 - t
        r.append(tuple(u**3*a + 3*u*u*t*b + 3*u*t*t*c + t**3*d for a, b, c, d in zip(p0, p1, p2, p3)))
    return r

def pip_mask(suit, size):
    """Anti-aliased suit symbol, drawn on a [-1,1] square."""
    k = 4; n = int(size * k); m = Image.new("L", (n, n), 0); d = ImageDraw.Draw(m)
    P = lambda pts: [((x + 1) * n / 2, (y + 1) * n / 2) for x, y in pts]
    def heart(f=1, dy=0):
        half = bez((0, -.5), (.12, -1.02), (.95, -1.0), (.86, -.3)) + bez((.86, -.3), (.78, .2), (.25, .45), (0, .95))
        pts = half + [(-x, y) for x, y in reversed(half)]
        return [(x * f, y * f + dy) for x, y in pts]
    def stem():
        half = bez((.05, .2), (.06, .6), (.16, .85), (.36, .95))
        return half + [(-x, y) for x, y in reversed(half)]
    if suit == "h": d.polygon(P(heart()), fill=255)
    elif suit == "d":
        q = bez((0, -.98), (.2, -.6), (.45, -.25), (.72, 0)) + bez((.72, 0), (.45, .25), (.2, .6), (0, .98))
        d.polygon(P(q + [(-x, y) for x, y in reversed(q)]), fill=255)
    elif suit == "s":
        d.polygon(P([(x, -y * .86 - .14) for x, y in heart()]), fill=255); d.polygon(P(stem()), fill=255)
    else:
        for cx, cy in ((0, -.52), (-.46, .2), (.46, .2)):
            r = .42; d.ellipse(P([(cx - r, cy - r), (cx + r, cy + r)]), fill=255)
        d.polygon(P([(-.2, -.2), (.2, -.2), (.2, .3), (-.2, .3)]), fill=255); d.polygon(P(stem()), fill=255)
    return m.resize((int(size), int(size)), Image.LANCZOS)

def pip(img, suit, cx, cy, size, flip=False, col=None):
    size *= S; m = pip_mask(suit, size)
    if flip: m = m.rotate(180)
    img.paste(col or COL[suit], (int(cx * S - size / 2), int(cy * S - size / 2)), m)

def blank():
    return Image.new("RGB", (W * S, H * S), CREAM)

def corner(img, text, suit, col):
    lay = Image.new("RGBA", img.size, (0, 0, 0, 0)); d = ImageDraw.Draw(lay)
    f = ImageFont.truetype(FONT, 88 * S)
    if text == "10":  # tight tracking so it fits the corner
        d.text((33 * S, 62 * S), "1", font=f, fill=col, anchor="mm"); d.text((69 * S, 62 * S), "0", font=f, fill=col, anchor="mm")
    else: d.text((52 * S, 62 * S), text, font=f, fill=col, anchor="mm")
    if suit:
        m = pip_mask(suit, 62 * S); lay.paste(col + (255,), (int(21 * S), int(112 * S)), m)
    img.paste(lay, (0, 0), lay); r = lay.rotate(180); img.paste(r, (0, 0), r)

L, C, R = 160, 250, 340
Y = [130, 350, 570]; Q = [130, 276.7, 423.3, 570]
LAY = {2: [(C, Y[0]), (C, Y[2])], 3: [(C, Y[0]), (C, Y[1]), (C, Y[2])],
    4: [(x, y) for x in (L, R) for y in (Y[0], Y[2])]}
LAY[5] = LAY[4] + [(C, Y[1])]
LAY[6] = [(x, y) for x in (L, R) for y in Y]
LAY[7] = LAY[6] + [(C, 240)]
LAY[8] = LAY[7] + [(C, 460)]
LAY[9] = [(x, y) for x in (L, R) for y in Q] + [(C, Y[1])]
LAY[10] = [(x, y) for x in (L, R) for y in Q] + [(C, 203), (C, 497)]

def star8(d, cx, cy, r, **k):
    for a in (0, 45):
        d.polygon([(cx + r * math.cos(math.radians(a + 45 + 90 * i)), cy + r * math.sin(math.radians(a + 45 + 90 * i))) for i in range(4)], **k)

def court(rank, suit):
    """Half figure in Tunisian dress, mirrored like a classic court card."""
    img = blank(); half = Image.new("RGBA", img.size, (0, 0, 0, 0)); d = ImageDraw.Draw(half)
    red = suit in "hd"
    main, alt = (RED, BLUE) if red else (BLUE, RED)
    if rank == "J": main, alt = alt, main
    s = lambda pts: [(x * S, y * S) for x, y in pts]
    def poly(pts, fill, w=3): d.polygon(s(pts), fill=fill); d.line(s(pts + [pts[0]]), fill=INK, width=w * S, joint="curve")
    def ell(x0, y0, x1, y1, fill, w=3): d.ellipse([x0*S, y0*S, x1*S, y1*S], fill=fill, outline=INK, width=w * S)
    def line(pts, fill=INK, w=3): d.line(s(pts), fill=fill, width=int(w * S), joint="curve")
    # backdrop: arch and tile stars
    d.rectangle([98*S, 78*S, 402*S, 350*S], fill=(247, 236, 208))
    for i in range(7):
        for j in range(6):
            star8(d, (110 + i * 47) * S, (92 + j * 47) * S, 11 * S, fill=(238, 220, 176))
    arch = [(128, 350), (128, 190)] + bez((128, 190), (128, 110), (200, 92), (250, 84)) + bez((250, 84), (300, 92), (372, 110), (372, 190)) + [(372, 350)]
    poly(arch, (252, 246, 228)); line(arch[1:-1], GOLD, 5)
    # robe
    if rank == "Q":  # sefseri veil behind the head
        veil = bez((250, 92), (165, 92), (168, 200), (138, 350)) + bez((362, 350), (332, 200), (335, 92), (250, 92))
        poly(veil, CREAM); line(bez((250, 103), (178, 103), (180, 205), (154, 350)), GOLD, 5); line(bez((250, 103), (322, 103), (320, 205), (346, 350)), GOLD, 5)
    robe = [(112, 350)] + bez((112, 350), (120, 262), (170, 246), (218, 232)) + [(282, 232)] + bez((282, 232), (330, 246), (380, 262), (388, 350))
    if rank == "Q": robe = [(152, 350)] + bez((152, 350), (150, 268), (185, 246), (222, 236)) + [(278, 236)] + bez((278, 236), (315, 246), (350, 268), (348, 350))
    poly(robe, main)
    for k in range(1, 4):  # embroidered stripes
        o = k * 26
        line([(112 + o + (18 if rank == "Q" else 0), 350), (178 + o * .55, 250)], GOLD, 4); line([(388 - o - (18 if rank == "Q" else 0), 350), (322 - o * .55, 250)], GOLD, 4)
    poly([(222, 234), (278, 234), (292, 350), (208, 350)], alt)
    for y in range(256, 350, 24): star8(d, 250 * S, y * S, 9 * S, fill=GOLD, outline=INK)
    line([(222, 234), (208, 350)], GOLD, 5); line([(278, 234), (292, 350)], GOLD, 5)
    # neck and face
    poly([(230, 205), (270, 205), (274, 236), (250, 250), (226, 236)], SKIN)
    if rank == "Q": ell(196, 112, 304, 226, (52, 34, 28))
    ell(206, 118, 294, 226, SKIN)
    if rank == "K":
        beard = [(206, 172)] + bez((206, 172), (206, 262), (240, 262), (250, 270)) + bez((250, 270), (260, 262), (294, 262), (294, 172)) + bez((294, 172), (284, 196), (262, 190), (250, 190)) + bez((250, 190), (238, 190), (216, 196), (206, 172))
        poly(beard, (86, 62, 48)); line(bez((226, 205), (232, 235), (244, 245), (250, 252)), (140, 108, 84), 2); line(bez((274, 205), (268, 235), (256, 245), (250, 252)), (140, 108, 84), 2)
    # features
    for x in (230, 270):
        ell(x - 11, 157, x + 11, 170, (255, 255, 255), 2); d.ellipse([(x-4)*S, 158*S, (x+4)*S, 168*S], fill=INK)
        line(bez((x - 14, 150), (x - 6, 143), (x + 6, 143), (x + 14, 150)), (60, 40, 32), 5 if rank != "Q" else 3)
    line([(250, 160), (244, 184), (254, 186)], (150, 100, 72), 3)
    d.ellipse([238*S, 199*S, 262*S, 208*S], fill=(186, 52, 52)); line([(236, 203), (264, 203)], (110, 24, 30), 2)
    if rank != "Q":
        m = bez((250, 192), (236, 186), (226, 194), (216, 186)) + bez((216, 186), (222, 206), (240, 202), (250, 197)) + bez((250, 197), (260, 202), (278, 206), (284, 186)) + bez((284, 186), (274, 194), (264, 186), (250, 192))
        d.polygon(s(m), fill=(60, 40, 32))
    # headwear
    if rank == "Q":
        dia = [(196, 146)] + bez((196, 146), (215, 118), (285, 118), (304, 146)) + [(306, 122), (284, 128), (276, 98), (258, 118), (250, 84), (242, 118), (224, 98), (216, 128), (194, 122)]
        poly(dia, GOLD)
        for x, y in ((250, 108), (225, 118), (275, 118)): ell(x - 6, y - 6, x + 6, y + 6, alt, 2)
        for x in (202, 298):
            ell(x - 7, 186, x + 7, 200, GOLD, 2); ell(x - 5, 200, x + 5, 214, alt, 2)
        for i in range(-3, 4): ell(250 + i * 13 - 6, 242 - abs(i) * 5 - 6, 250 + i * 13 + 6, 242 - abs(i) * 5 + 6, GOLD, 2)
        # jasmine posy (machmoum)
        line([(334, 330), (326, 268)], (40, 110, 60), 6)
        for a in range(6):
            x, y = 324 + 15 * math.cos(a * 1.047), 256 + 15 * math.sin(a * 1.047); ell(x - 9, y - 9, x + 9, y + 9, (255, 255, 255), 2)
        ell(317, 249, 331, 263, GOLD, 2)
        ell(318, 300, 346, 326, SKIN)
    else:
        top = 88 if rank == "J" else 96  # chechia
        cap = [(200, 146), (208, top)] + bez((208, top), (225, top - 10), (275, top - 10), (292, top)) + [(300, 146)] + bez((300, 146), (275, 130), (225, 130), (200, 146))
        poly(cap, (196, 28, 36))
        if rank == "K":
            crown = [(196, 150), (196, 106), (215, 124), (226, 90), (240, 118), (250, 82), (260, 118), (274, 90), (285, 124), (304, 106), (304, 150)] + bez((304, 150), (275, 132), (225, 132), (196, 150))
            poly(crown, GOLD)
            for x in (218, 250, 282): ell(x - 7, 121, x + 7, 135, main, 2)
            line([(150, 350), (150, 172)], INK, 12); line([(150, 350), (150, 172)], GOLD, 7)  # sceptre
            ell(134, 142, 166, 174, alt); star8(d, 150 * S, 158 * S, 11 * S, fill=GOLD); ell(134, 284, 168, 314, SKIN)
        else:
            line([(250, top - 7), (306, top + 4), (312, 150)], (30, 40, 90), 5)
            for k in (-7, 0, 7): line([(312, 146), (312 + k, 184)], (30, 40, 90), 5)
            line([(346, 350), (346, 150)], INK, 11); line([(346, 350), (346, 150)], (150, 96, 50), 6)  # lance
            poly([(346, 104), (362, 146), (346, 160), (330, 146)], (205, 210, 220)); ell(329, 288, 363, 318, SKIN)
    # keep only the upper half, then mirror it
    half.paste((0, 0, 0, 0), (0, 350 * S, W * S, H * S)); half.paste((0, 0, 0, 0), (0, 0, 98 * S, H * S)); half.paste((0, 0, 0, 0), (402 * S, 0, W * S, H * S))
    img.paste(half, (0, 0), half); r = half.rotate(180); img.paste(r, (0, 0), r)
    d2 = ImageDraw.Draw(img); d2.line([98*S, 350*S, 402*S, 350*S], fill=GOLD, width=8*S); d2.line([98*S, 345*S, 402*S, 345*S], fill=INK, width=2*S); d2.line([98*S, 355*S, 402*S, 355*S], fill=INK, width=2*S)
    d2.rectangle([96*S, 76*S, 404*S, 624*S], outline=INK, width=3 * S)
    pip(img, suit, 126, 112, 46); pip(img, suit, 374, 588, 46, True)
    return img

def joker(col, main):
    img = blank(); d = ImageDraw.Draw(img); s = lambda pts: [(x * S, y * S) for x, y in pts]
    def poly(pts, fill, w=4): d.polygon(s(pts), fill=fill); d.line(s(pts + [pts[0]]), fill=INK, width=w * S, joint="curve")
    def ell(x0, y0, x1, y1, fill, w=4): d.ellipse([x0*S, y0*S, x1*S, y1*S], fill=fill, outline=INK, width=w * S)
    for i in range(24):
        a = i * math.pi / 12; d.polygon(s([(250, 350), (250 + 160 * math.cos(a - .06), 350 + 200 * math.sin(a - .06)), (250 + 160 * math.cos(a + .06), 350 + 200 * math.sin(a + .06))]), fill=(247, 233, 196))
    for i in range(9):
        a0, a1 = math.pi * i / 9, math.pi * (i + 1) / 9; am = (a0 + a1) / 2
        poly([(250 + 60 * math.cos(a0), 440 + 30 * math.sin(a0)), (250 + 125 * math.cos(am), 455 + 85 * math.sin(am)), (250 + 60 * math.cos(a1), 440 + 30 * math.sin(a1))], main if i % 2 else GOLD, 3)
    poly(bez((190, 310), (150, 190), (110, 200), (92, 290)) + bez((92, 290), (130, 260), (150, 320), (196, 350)), main)
    poly(bez((310, 310), (350, 190), (390, 200), (408, 290)) + bez((408, 290), (370, 260), (350, 320), (304, 350)), BLUE if main == RED else GOLD)
    poly(bez((186, 330), (180, 200), (225, 170), (250, 120)) + bez((250, 120), (275, 170), (320, 200), (314, 330)), GOLD if main == RED else RED)
    for x, y in ((92, 296), (408, 296), (250, 116)): ell(x - 17, y - 17, x + 17, y + 17, GOLD)
    ell(182, 285, 318, 460, SKIN)
    poly([(180, 325)] + bez((180, 325), (215, 295), (285, 295), (320, 325)) + bez((320, 340), (285, 312), (215, 312), (180, 340)), main)
    for x in (222, 278):
        poly([(x, 340), (x + 13, 362), (x, 386), (x - 13, 362)], (255, 255, 255), 3); d.ellipse([(x-6)*S, 356*S, (x+6)*S, 368*S], fill=INK)
    ell(236, 374, 264, 402, RED); ell(194, 388, 220, 412, (232, 150, 130), 1); ell(280, 388, 306, 412, (232, 150, 130), 1)
    m = bez((208, 408), (225, 450), (275, 450), (292, 408)) + bez((292, 408), (270, 426), (230, 426), (208, 408)); poly(m, (150, 20, 34), 3)
    lay = Image.new("RGBA", img.size, (0, 0, 0, 0)); dd = ImageDraw.Draw(lay); f = ImageFont.truetype(FONT, 54 * S)
    for i, ch in enumerate("JOKER"): dd.text((46 * S, (58 + i * 52) * S), ch, font=f, fill=col, anchor="mm")
    img.paste(lay, (0, 0), lay); r = lay.rotate(180); img.paste(r, (0, 0), r)
    return img

def back():
    img = Image.new("RGB", (W * S, H * S), CREAM); d = ImageDraw.Draw(img)
    d.rectangle([24*S, 24*S, (W-24)*S, (H-24)*S], fill=(140, 18, 30))
    step = 56.5
    for j in range(13):
        for i in range(9):
            x, y = (24 + i * step) * S, (24 + j * 54.3) * S
            if (i + j) % 2 == 0:
                star8(d, x, y, 31 * S, fill=(226, 172, 58)); star8(d, x, y, 25 * S, fill=(247, 240, 222)); star8(d, x, y, 14 * S, fill=(30, 66, 130)); d.ellipse([x-5*S, y-5*S, x+5*S, y+5*S], fill=GOLD)
            else:
                k = 17 * S; d.polygon([(x, y-k), (x+k, y), (x, y+k), (x-k, y)], fill=(178, 34, 44), outline=GOLD, width=2*S)
    for o, c, w in ((0, CREAM, 24), (24, GOLD, 6), (30, (90, 10, 20), 5)):
        d.rectangle([o*S, o*S, (W-o)*S - 1, (H-o)*S - 1], outline=c, width=w*S)
    return img

def save(img, name):
    ImageDraw.Draw(img).rounded_rectangle([0, 0, W*S - 1, H*S - 1], 33 * S, outline=(168, 162, 150), width=3 * S)  # printed edge
    img.resize((W, H), Image.LANCZOS).save(os.path.join(OUT, name + ".png"), optimize=True)

def big(text, suit, art=None):
    """Large-index face for cards on the table of a phone: the left 40% says it all."""
    img = blank(); col = COL[suit]
    f = ImageFont.truetype(FONT, 270 * S); m = Image.new("L", (900 * S, 400 * S), 0)
    ImageDraw.Draw(m).text((450 * S, 200 * S), text, font=f, fill=255, anchor="mm"); m = m.crop(m.getbbox())
    h = 205 * S if text not in "QJ" else 225 * S; w = min(int(m.width * h / m.height), 172 * S)
    m = m.resize((w, h), Image.LANCZOS); img.paste(col, (int(106 * S - w / 2), 38 * S), m)
    pip(img, suit, 106, 350, 172)
    if art: a = art.crop((96*S, 76*S, 404*S, 624*S)).resize((250 * S, 445 * S), Image.LANCZOS); img.paste(a, (222 * S, 228 * S))
    else: pip(img, suit, 345, 520, 270)
    return img

def big_joker(art):
    img = blank(); a = art.crop((74*S, 96*S, 426*S, 546*S))
    img.paste(a.resize((190 * S, 243 * S), Image.LANCZOS), (12 * S, 36 * S))
    f = ImageFont.truetype(FONT, 100 * S)
    for i, ch in enumerate("JKR"): ImageDraw.Draw(img).text((106 * S, (345 + i * 105) * S), ch, font=f, fill=INK, anchor="mm")
    img.paste(a.resize((262 * S, 335 * S), Image.LANCZOS), (216 * S, 330 * S))
    return img

os.makedirs(os.path.join(OUT, "big"), exist_ok=True)
names = {1: "A", 11: "J", 12: "Q", 13: "K"}
for suit in SUITS:
    for r in range(1, 14):
        t = names.get(r, str(r)); save(big(t, suit, court(t, suit) if r > 10 else None), "big/%s%02d" % (suit, r))
save(big_joker(joker(RED, RED)), "big/joker_red"); save(big_joker(joker(BLACK, BLUE)), "big/joker_black")
if "big" in sys.argv: sys.exit()
for si, suit in enumerate(SUITS):
    for r in range(1, 14):
        t = names.get(r, str(r))
        if r > 10: img = court(t, suit)
        else:
            img = blank()
            if r == 1:
                pip(img, suit, C, 350, 250 if suit == "s" else 190)
                if suit == "s": pip(img, suit, C, 340, 120, col=CREAM); star8(ImageDraw.Draw(img), C*S, 338*S, 30*S, fill=GOLD)
            else:
                for x, y in LAY[r]: pip(img, suit, x, y, 96, y > 351)
        corner(img, t, suit, COL[suit]); save(img, "%s%02d" % (suit, r))
save(joker(RED, RED), "joker_red"); save(joker(BLACK, BLUE), "joker_black"); save(back(), "back")

ic = Image.new("RGBA", (512, 512), (0, 0, 0, 0)); d = ImageDraw.Draw(ic); d.rounded_rectangle([0, 0, 511, 511], 96, fill=(150, 20, 32)); star8(d, 256, 256, 235, fill=(172, 34, 44))
for n, a, dx in (("joker_red", 18, -95), ("h13", 0, 0), ("s01", -18, 95)):
    c = Image.open(os.path.join(OUT, n + ".png")).convert("RGBA").resize((230, 322), Image.LANCZOS)
    m = Image.new("L", c.size, 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, 229, 321], 18, fill=255); c.putalpha(m)
    c = c.rotate(a, expand=True, resample=Image.BICUBIC); ic.alpha_composite(c, (256 + dx - c.width // 2, 262 + abs(dx) // 5 - c.height // 2))
ic.save(os.path.join(OUT, "..", "icon.png")); ic.save(os.path.join(OUT, "..", "icon.ico"), sizes=[(16,16),(32,32),(48,48),(64,64),(128,128),(256,256)])
