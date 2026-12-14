#!/usr/bin/env python3
"""Create pre-rendered Touch Bar mascot animation frames from icons/*.jpg.

Pillow is only needed by project maintainers when regenerating artwork. The
installer copies the generated PNG frames and does not need Pillow.
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "icons"
OUTPUT = ROOT / "Resources" / "Mascot"
OUTPUT.mkdir(parents=True, exist_ok=True)

SOURCES = {
    "idle": ("idle.jpg", None),
    "thinking": ("thinking.jpg", None),
    "coding": ("coding:typing.jpg", 360),
    "finished": ("finished.jpg", None),
    "error": ("error.jpg", 360),
}


def source_frame(state):
    filename, crop_height = SOURCES[state]
    image = Image.open(SOURCE / filename).convert("RGB")
    if crop_height:
        image = image.crop((0, 0, image.width, min(crop_height, image.height)))
    bounds = image.convert("L").point(lambda value: 255 if value > 18 else 0).getbbox()
    left, top, right, bottom = bounds
    padding = 8
    return image.crop((max(0, left - padding), max(0, top - padding),
                       min(image.width, right + padding), min(image.height, bottom + padding)))


def glow(image, rect, factor=1.3, hue="cyan"):
    pixels = image.load()
    for y in range(rect[1], rect[3]):
        for x in range(rect[0], rect[2]):
            red, green, blue = pixels[x, y]
            if hue == "cyan" and green > 115 and blue > 145 and red < 175:
                pixels[x, y] = tuple(min(255, int(channel * factor)) for channel in (red, green, blue))
            elif hue == "orange" and red > 140 and red > green * 1.2 and green > blue * 1.15:
                pixels[x, y] = tuple(min(255, int(channel * factor)) for channel in (red, green, blue))


def pulse_thinking_dots(image):
    pixels = image.load()
    for y in range(125, 142):
        for x in range(137, 181):
            red, green, blue = pixels[x, y]
            if min(red, green, blue) > 190:
                pixels[x, y] = tuple(min(255, int(channel * 1.2)) for channel in (red, green, blue))


def press_keys(image, first_row):
    pixels = image.load()
    for y in range(231, 258):
        for x in range(93, 254):
            red, green, blue = pixels[x, y]
            luminance = (red + green + blue) / 3
            if 55 < luminance < 180 and max(red, green, blue) - min(red, green, blue) < 45:
                column = (x // 12) % 2
                row = (y // 7) % 2
                if row == (0 if first_row else 1) and column == (0 if first_row else 1):
                    pixels[x, y] = (min(235, int(red * .82)), min(255, int(green * 1.12)), min(255, int(blue * 1.18)))


def blink(image, eyes, face_color):
    draw = ImageDraw.Draw(image)
    for left, top, right, bottom in eyes:
        draw.rectangle((left, top, right, bottom), fill=face_color)
        mid = (top + bottom) // 2
        draw.line((left + 2, mid, right - 2, mid), fill=(82, 163, 218), width=2)


def sparkle(image, center, color=(228, 250, 255)):
    x, y = center
    draw = ImageDraw.Draw(image)
    draw.point((x, y), fill=color)
    draw.point((x - 2, y), fill=color)
    draw.point((x + 2, y), fill=color)
    draw.point((x, y - 2), fill=color)
    draw.point((x, y + 2), fill=color)


def make_frames(state, base):
    frames = []
    if state == "idle":
        frames.append(base.copy())
        frame = base.copy()
        glow(frame, (230, 88, 310, 155), 1.5)  # cyan command prompt
        glow(frame, (67, 0, 111, 51), 1.25)    # antenna light
        frames.append(frame)
        frame = base.copy()
        blink(frame, [(109, 125, 129, 144), (169, 125, 189, 146)], (111, 197, 237))
        frames.append(frame)
        frames.append(base.copy())
        frames.append(base.copy())
        frame = base.copy()
        glow(frame, (230, 88, 310, 155), 1.35)
        frames.append(frame)
    elif state == "thinking":
        frames.append(base.copy())
        frame = base.copy()
        glow(frame, (55, 0, 126, 73), 1.5)      # thought antenna orb
        pulse_thinking_dots(frame)
        frames.append(frame)
        frames.append(base.copy())
        frame = base.copy()
        blink(frame, [(97, 134, 117, 154)], (112, 196, 235))
        pulse_thinking_dots(frame)
        frames.append(frame)
        frames.append(base.copy())
        frame = base.copy()
        glow(frame, (55, 0, 126, 73), 1.25)
        frames.append(frame)
    elif state == "coding":
        frames.append(base.copy())
        frame = base.copy()
        glow(frame, (215, 90, 300, 230), 1.65)  # floating code glyphs
        frames.append(frame)
        frame = base.copy()
        press_keys(frame, first_row=True)        # alternating key presses
        frames.append(frame)
        frame = base.copy()
        blink(frame, [(100, 138, 118, 164), (147, 138, 166, 164)], (111, 194, 232))
        frames.append(frame)
        frame = base.copy()
        glow(frame, (220, 170, 300, 232), 1.5)
        press_keys(frame, first_row=False)
        frames.append(frame)
        frames.append(base.copy())
    elif state == "finished":
        frames.append(base.copy())
        frame = base.copy()
        glow(frame, (237, 48, 326, 112), 1.55)  # cyan check mark
        frames.append(frame)
        frame = base.copy()
        sparkle(frame, (299, 101))
        frames.append(frame)
        frames.append(base.copy())
        frame = base.copy()
        glow(frame, (253, 65, 314, 110), 1.7)
        sparkle(frame, (322, 117))
        frames.append(frame)
        frames.append(base.copy())
    else:  # error / warning
        frames.append(base.copy())
        frame = base.copy()
        glow(frame, (215, 48, 319, 139), 1.3, hue="orange")  # warning triangle and x
        glow(frame, (54, 0, 184, 72), 1.4, hue="orange")     # antenna alert rays
        frames.append(frame)
        frames.append(base.copy())
        frame = base.copy()
        glow(frame, (225, 52, 317, 140), 1.7, hue="orange")
        frames.append(frame)
        frame = base.copy()
        glow(frame, (70, 112, 207, 204), 1.15, hue="orange") # worried face
        frames.append(frame)
        frames.append(base.copy())
    return frames


for state in SOURCES:
    base = source_frame(state)
    for index, frame in enumerate(make_frames(state, base)):
        frame.save(OUTPUT / f"{state}-{index:02d}.png", format="PNG", optimize=True)
    print(f"Generated {state} frames: {base.width}x{base.height}")
