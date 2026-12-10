"""The splash shown while the game starts: assets/brand/splash.png (1080x1920, shown centred and kept in proportion on
the background colour set in project.godot, #0b0f14, which it fades into at its edges). The icon (rendered by
tools/make_brand_art.gd), the title in the game's display face (Chakra Petch Bold), an amber rule and the line under it.
    python3 tools/make_splash.py
"""
from PIL import Image, ImageDraw, ImageFont, ImageFilter

W, H = 1080, 1920
BG = (11, 15, 20)
img = Image.new("RGB", (W, H), BG)
# a soft amber glow behind the mark, like the garage's turntable light
glow = Image.new("L", (W, H), 0)
gd = ImageDraw.Draw(glow)
gd.ellipse((W / 2 - 420, H / 2 - 520, W / 2 + 420, H / 2 + 120), fill=90)
glow = glow.filter(ImageFilter.GaussianBlur(160))
img = Image.composite(Image.new("RGB", (W, H), (120, 78, 18)), img, glow)
icon = Image.open("assets/brand/icon_512.png").convert("RGBA").resize((380, 380), Image.LANCZOS)
img.paste(icon, ((W - 380) // 2, H // 2 - 420), icon)
d = ImageDraw.Draw(img)
title = ImageFont.truetype("assets/fonts/ChakraPetch-Bold.ttf", 128)
small = ImageFont.truetype("assets/fonts/ChakraPetch-SemiBold.ttf", 34)
t = "REDLINE RUSH"
tw = d.textlength(t, font=title)
d.text(((W - tw) / 2, H // 2 + 20), t, font=title, fill=(243, 245, 239))
d.rectangle((W / 2 - 90, H // 2 + 186, W / 2 + 90, H // 2 + 192), fill=(245, 181, 46))
s = "HIGHWAY  ·  TRAFFIC  ·  RIVALS"
sw = d.textlength(s, font=small)
d.text(((W - sw) / 2, H // 2 + 222), s, font=small, fill=(150, 160, 168))
img.save("assets/brand/splash.png")
print("wrote assets/brand/splash.png")
