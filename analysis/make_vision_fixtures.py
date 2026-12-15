from pathlib import Path
from PIL import Image

folder = Path(__file__).resolve().parent
root = folder.parent
canvas = Image.new("L", (640, 360), 0)
for digit in range(10):
    mask = Image.open(root / "assets/digit_photo" / f"digit_{digit}.png").convert("L")
    canvas.paste(mask, (70 + digit % 5 * 110, 34 + digit // 5 * 148))
for half in (False, True):
    picture = canvas.resize((320, 180), Image.Resampling.BOX) if half else canvas
    # 2D soft shadow, plus a background illumination ramp.
    width, height = picture.size
    gray = [
        max(0, 215 - x * 35 // width - max(0, 70 - abs(2*y-height)*130//height) - ink*140//255)
        for y in range(height) for x in range(width) for ink in (picture.getpixel((x,y)),)
    ]
    path = folder / ("vision_half.mem" if half else "vision_native.mem")
    path.write_text(" ".join(f"{value:02x}" for value in gray), encoding="ascii")
