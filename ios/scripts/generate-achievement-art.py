#!/usr/bin/env python3
"""Generate the seven original Game Center achievement images for Zoom Town.

512 x 512 RGB PNGs, flat toy style, no text, opaque. Output:
ios/AppStore/achievements/<achievement-id>.png
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 512
SCALE = 2
S = SIZE * SCALE

OUT = Path(__file__).resolve().parent.parent / "AppStore" / "achievements"

SKY = "#87D2F2"
SKY_DEEP = "#3FA9E0"
NAVY = "#1F3B66"
BLUE = "#3B82D6"
CREAM = "#FFF6E3"
SNOW = "#F6FCFF"
GOLD = "#FFC94A"
ORANGE = "#F5A623"
TOMATO = "#E4573D"
LIME = "#ADFF2F"
PURPLE = "#8338EC"
PINK = "#E8508B"
MINT = "#8DEFC9"
WHITE = "#FFFFFF"


def rgb(hex_color: str) -> tuple[int, int, int]:
    value = hex_color.lstrip("#")
    return tuple(int(value[i : i + 2], 16) for i in (0, 2, 4))


def s(value: float) -> int:
    # Coordinates are authored in 512 px space and supersampled by SCALE.
    return round(value * SCALE)


def new_canvas(top: str, bottom: str) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    image = Image.new("RGB", (S, S), rgb(top))
    draw = ImageDraw.Draw(image)
    top_rgb, bottom_rgb = rgb(top), rgb(bottom)
    for y in range(S):
        t = y / (S - 1)
        color = tuple(round(top_rgb[i] * (1 - t) + bottom_rgb[i] * t) for i in range(3))
        draw.line([(0, y), (S, y)], fill=color)
    return image, draw


def circle(draw: ImageDraw.ImageDraw, cx: float, cy: float, r: float, fill: str, outline: str | None = None, width: int = 0) -> None:
    box = [s(cx - r), s(cy - r), s(cx + r), s(cy + r)]
    draw.ellipse(box, fill=rgb(fill), outline=rgb(outline) if outline else None, width=width * SCALE)


def ellipse(draw: ImageDraw.ImageDraw, cx: float, cy: float, rx: float, ry: float, fill: str) -> None:
    draw.ellipse([s(cx - rx), s(cy - ry), s(cx + rx), s(cy + ry)], fill=rgb(fill))


def rect(draw: ImageDraw.ImageDraw, x0: float, y0: float, x1: float, y1: float, fill: str, radius: float = 0) -> None:
    box = [s(x0), s(y0), s(x1), s(y1)]
    if radius:
        draw.rounded_rectangle(box, radius=s(radius), fill=rgb(fill))
    else:
        draw.rectangle(box, fill=rgb(fill))


def polygon(draw: ImageDraw.ImageDraw, points: list[tuple[float, float]], fill: str) -> None:
    draw.polygon([(s(x), s(y)) for x, y in points], fill=rgb(fill))


def star(draw: ImageDraw.ImageDraw, cx: float, cy: float, outer: float, inner: float, points: int, fill: str, rotation: float = -math.pi / 2) -> None:
    coords: list[tuple[float, float]] = []
    for index in range(points * 2):
        angle = rotation + index * math.pi / points
        radius = outer if index % 2 == 0 else inner
        coords.append((cx + math.cos(angle) * radius, cy + math.sin(angle) * radius))
    polygon(draw, coords, fill)


def snowflake(draw: ImageDraw.ImageDraw, cx: float, cy: float, r: float, color: str, width: int = 8) -> None:
    line_width = width * SCALE
    c = rgb(color)
    for index in range(6):
        angle = index * math.pi / 3
        x1, y1 = cx + math.cos(angle) * r, cy + math.sin(angle) * r
        draw.line([(s(cx), s(cy)), (s(x1), s(y1))], fill=c, width=line_width)
        for branch in (-1, 1):
            bx = cx + math.cos(angle) * r * 0.62
            by = cy + math.sin(angle) * r * 0.62
            ba = angle + branch * math.pi / 3
            draw.line(
                [(s(bx), s(by)), (s(bx + math.cos(ba) * r * 0.34), s(by + math.sin(ba) * r * 0.34))],
                fill=c,
                width=line_width,
            )


def balloon(draw: ImageDraw.ImageDraw, cx: float, cy: float, rx: float, ry: float, color: str, swing: float) -> None:
    line = rgb(NAVY)
    draw.line([(s(cx), s(cy + ry * 0.9)), (s(cx + swing * 0.45), s(cy + ry * 1.25)), (s(cx + swing), s(cy + ry * 1.55))], fill=line, width=5 * SCALE)
    ellipse(draw, cx, cy, rx, ry, color)
    ellipse(draw, cx - rx * 0.32, cy - ry * 0.35, rx * 0.2, ry * 0.16, WHITE)
    polygon(draw, [(cx - rx * 0.16, cy + ry * 0.94), (cx + rx * 0.16, cy + ry * 0.94), (cx, cy + ry * 1.16)], color)


def save(image: Image.Image, name: str) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    resized = image.resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    resized.convert("RGB").save(OUT / f"{name}.png", "PNG", optimize=True)


def first_race() -> Image.Image:
    image, draw = new_canvas(SKY, "#DDF2FF")
    # rolling snowy hills
    ellipse(draw, 80, 500, 260, 150, "#C7E9F8")
    ellipse(draw, 450, 520, 280, 150, "#AFDCF0")
    # winding road
    polygon(draw, [(150, 512), (362, 512), (310, 300), (252, 300)], "#8FA6BF")
    polygon(draw, [(195, 512), (317, 512), (292, 300), (268, 300)], CREAM)
    for y, half in [(430, 26), (360, 18), (315, 12)]:
        rect(draw, 256 - half, y, 256 + half, y + 16, GOLD, 8)
    # little orange toy car
    rect(draw, 168, 220, 344, 310, ORANGE, 28)
    rect(draw, 205, 158, 308, 232, TOMATO, 26)
    rect(draw, 222, 174, 291, 216, SKY, 14)
    circle(draw, 202, 312, 40, NAVY)
    circle(draw, 202, 312, 18, CREAM)
    circle(draw, 310, 312, 40, NAVY)
    circle(draw, 310, 312, 18, CREAM)
    circle(draw, 168, 250, 14, GOLD)
    circle(draw, 344, 250, 14, GOLD)
    # checkered flag
    rect(draw, 384, 128, 398, 300, WHITE, 5)
    for row in range(3):
        for col in range(3):
            if (row + col) % 2 == 0:
                rect(draw, 398 + col * 26, 132 + row * 26, 424 + col * 26, 158 + row * 26, NAVY)
    circle(draw, 392, 116, 10, GOLD)
    return image


def eight_balloons() -> Image.Image:
    image, draw = new_canvas("#4FB6E8", "#CFF0FF")
    ellipse(draw, 256, 580, 420, 210, "#E6F7FF")
    ellipse(draw, 60, 500, 200, 130, "#BFE6F7")
    colors = [PINK, GOLD, LIME, PURPLE, ORANGE, MINT, TOMATO, "#4FC3F7"]
    positions = [(96, 150), (212, 112), (330, 134), (432, 172), (140, 286), (262, 250), (378, 282), (470, 314)]
    for (cx, cy), color, index in zip(positions, colors, range(8)):
        balloon(draw, cx, cy, 62, 78, color, (-1) ** index * 24)
        star(draw, cx, cy - 6, 22, 9, 5, WHITE)
    return image


def three_stars() -> Image.Image:
    image, draw = new_canvas(PURPLE, "#2A1B63")
    circle(draw, 120, 106, 170, "#6B2BD9")
    circle(draw, 440, 420, 200, "#4A1FA8")
    for cx, cy, r, angle in [(256, 158, 78, -math.pi / 2), (132, 330, 78, -math.pi / 2 - 0.08), (382, 330, 78, -math.pi / 2 + 0.08)]:
        circle(draw, cx + 8, cy + 12, r * 0.98, "#3E1A92")
        star(draw, cx, cy, r, r * 0.46, 5, GOLD, angle)
        star(draw, cx - 8, cy - 10, r * 0.55, r * 0.25, 5, "#FFE9A6", angle)
    for x, y, r in [(60, 60, 12), (458, 96, 10), (250, 470, 12), (48, 430, 9), (420, 260, 8), (190, 52, 8)]:
        circle(draw, x, y, r, "#FFE9A6")
    return image


def snow_day() -> Image.Image:
    image, draw = new_canvas("#58B8EA", "#E8F7FF")
    ellipse(draw, 256, 560, 440, 220, SNOW)
    ellipse(draw, 90, 520, 240, 150, "#E2F3FC")
    # snowy hill with three little peaks
    polygon(draw, [(60, 430), (156, 318), (250, 430)], "#FFFFFF")
    polygon(draw, [(188, 442), (318, 284), (452, 442)], "#FFFDF7")
    polygon(draw, [(330, 448), (420, 350), (512, 442)], "#EDF8FE")
    polygon(draw, [(276, 366), (318, 314), (360, 368)], "#C7E9F8")
    # evergreen trees
    for x, y, size in [(92, 430, 1.0), (436, 440, 0.86)]:
        rect(draw, x - 9 * size, y, x + 9 * size, y + 40 * size, "#8A5A36")
        for tier in range(3):
            half = (52 - tier * 11) * size
            top = y - (56 + tier * 40) * size
            polygon(draw, [(x - half, y - tier * 34 * size), (x, top - 12 * size), (x + half, y - tier * 34 * size)], "#2F8F6B")
            polygon(draw, [(x - half * 0.55, y - tier * 34 * size - 4 * size), (x, top - 12 * size), (x + half * 0.55, y - tier * 34 * size - 4 * size)], "#FFFFFF")
    snowflake(draw, 256, 118, 60, WHITE, 9)
    for x, y, r in [(110, 120, 10), (408, 96, 12), (440, 190, 8), (78, 236, 9), (180, 206, 7), (352, 188, 8)]:
        circle(draw, x, y, r, WHITE)
    return image


def snow_perfect() -> Image.Image:
    image, draw = new_canvas("#4FA9E4", "#DFF5FF")
    ellipse(draw, 256, 560, 450, 220, "#FFFFFF")
    snowflake(draw, 96, 104, 48, WHITE, 7)
    snowflake(draw, 420, 132, 40, WHITE, 6)
    for cx, cy, r, angle in [(256, 210, 88, -math.pi / 2), (118, 340, 66, -math.pi / 2 - 0.06), (394, 340, 66, -math.pi / 2 + 0.06)]:
        circle(draw, cx + 4, cy + 8, r, "#C7E9F8")
        star(draw, cx, cy, r, r * 0.46, 5, GOLD, angle)
        star(draw, cx - 10, cy - 10, r * 0.52, r * 0.24, 5, "#FFF0B8", angle)
    for x, y, r in [(70, 260, 10), (452, 252, 9), (184, 62, 9), (352, 62, 8), (256, 466, 12), (128, 450, 9), (390, 452, 10)]:
        circle(draw, x, y, r, WHITE)
    return image


def snowplow_rider() -> Image.Image:
    image, draw = new_canvas("#3D8ED8", "#BDE8FB")
    ellipse(draw, 256, 580, 460, 220, "#EDF9FF")
    # polar bear face
    circle(draw, 178, 188, 52, WHITE)
    circle(draw, 334, 188, 52, WHITE)
    circle(draw, 178, 188, 26, "#D8EEF9")
    circle(draw, 334, 188, 26, "#D8EEF9")
    ellipse(draw, 256, 278, 118, 110, WHITE)
    ellipse(draw, 256, 320, 52, 40, "#E4F3FB")
    ellipse(draw, 256, 302, 25, 16, NAVY)
    circle(draw, 212, 262, 12, NAVY)
    circle(draw, 300, 262, 12, NAVY)
    circle(draw, 208, 258, 4, WHITE)
    circle(draw, 296, 258, 4, WHITE)
    draw.arc([s(240), s(308), s(272), s(340)], 20, 160, fill=rgb(NAVY), width=5 * SCALE)
    # snowplow blade
    polygon(draw, [(46, 430), (172, 376), (466, 376), (466, 452), (172, 452), (76, 488)], ORANGE)
    polygon(draw, [(46, 430), (172, 376), (172, 400), (70, 446)], "#FFD27A")
    for x in range(86, 452, 56):
        circle(draw, x, 416, 7, CREAM)
    # snow spray
    for x, y, r in [(36, 360, 16), (96, 338, 12), (470, 348, 15), (444, 316, 9), (140, 318, 9)]:
        circle(draw, x, y, r, WHITE)
    return image


def trophy() -> Image.Image:
    image, draw = new_canvas("#FFB64D", "#FFE7B0")
    circle(draw, 110, 110, 150, "#FFC96B")
    circle(draw, 420, 420, 190, "#FFA53A")
    # handles
    draw.arc([s(116), s(150), s(256), s(330)], 90, 270, fill=rgb("#D98A1C"), width=26 * SCALE)
    draw.arc([s(256), s(150), s(396), s(330)], 270, 90, fill=rgb("#D98A1C"), width=26 * SCALE)
    # cup
    polygon(draw, [(160, 134), (352, 134), (328, 292), (286, 340), (226, 340), (184, 292)], GOLD)
    polygon(draw, [(168, 140), (208, 140), (226, 326), (222, 334), (214, 336), (184, 290)], "#FFE08A")
    polygon(draw, [(304, 140), (352, 134), (328, 292), (286, 340), (270, 340), (302, 288)], "#E8A31E")
    ellipse(draw, 256, 140, 96, 22, "#FFE9A6")
    ellipse(draw, 256, 140, 82, 15, "#C98615")
    # stem + base
    rect(draw, 236, 338, 276, 396, "#E8A31E", 8)
    rect(draw, 196, 396, 316, 428, GOLD, 10)
    rect(draw, 172, 426, 340, 466, "#D98A1C", 14)
    rect(draw, 196, 432, 316, 446, "#FFE08A", 7)
    star(draw, 256, 236, 34, 15, 5, "#FFF6E3")
    for x, y, r in [(86, 76, 12), (424, 96, 10), (70, 260, 8), (448, 250, 11), (420, 468, 8), (96, 452, 9)]:
        circle(draw, x, y, r, "#FFF3D0")
    return image


GENERATORS = {
    "zt.first_race": first_race,
    "zt.eight_balloons": eight_balloons,
    "zt.three_stars": three_stars,
    "zt.snow_day": snow_day,
    "zt.snow_perfect": snow_perfect,
    "zt.snowplow_rider": snowplow_rider,
    "zt.trophy": trophy,
}


def main() -> None:
    for name, generator in GENERATORS.items():
        save(generator(), name)
        print(f"wrote {OUT / (name + '.png')}")


if __name__ == "__main__":
    main()
