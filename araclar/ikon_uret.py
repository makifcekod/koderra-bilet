"""Koderra Bilet program ikonunu (assets/app_icon.png) uretir. Koderra renkleri."""
import sys
from PIL import Image, ImageDraw, ImageFont

N = 1024
LACIVERT = (15, 42, 68, 255)
TURKUAZ = (20, 184, 166, 255)
BEYAZ = (255, 255, 255, 255)

img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.rounded_rectangle([0, 0, N - 1, N - 1], radius=220, fill=LACIVERT)
# bilet govdesi
x0, y0, x1, y1 = 150, 300, 874, 724
d.rounded_rectangle([x0, y0, x1, y1], radius=60, fill=TURKUAZ)
# kenar centikleri
r = 62
cy = (y0 + y1) // 2
d.ellipse([x0 - r, cy - r, x0 + r, cy + r], fill=LACIVERT)
d.ellipse([x1 - r, cy - r, x1 + r, cy + r], fill=LACIVERT)
# kocan kesik cizgisi
kx = 600
for y in range(y0 + 40, y1 - 30, 56):
    d.rounded_rectangle([kx - 8, y, kx + 8, y + 30], radius=8, fill=LACIVERT)
# kocan: kucuk QR deseni
q = 30
qx, qy = 640, cy - 75
desen = ["11101", "10101", "11011", "00110", "10111"]
for i, sat in enumerate(desen):
    for j, c in enumerate(sat):
        if c == "1":
            d.rectangle([qx + j * q, qy + i * q, qx + j * q + q - 6, qy + i * q + q - 6], fill=LACIVERT)
# KB harfleri
try:
    f = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 230)
except OSError:
    f = ImageFont.load_default()
d.text((375, cy), "KB", font=f, fill=BEYAZ, anchor="mm")
img.save(sys.argv[1] if len(sys.argv) > 1 else "app_icon.png")
print("ikon yazildi")
