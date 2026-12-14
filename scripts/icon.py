"""アイコン：雪の夜の家の断面と、黄色い見張りの光、赤いマフラーの小さな影（1024×1024、透過なし）"""
from PIL import Image, ImageDraw, ImageFilter
import pathlib, random
S = 1024
out = pathlib.Path(__file__).resolve().parents[1] / "App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
img = Image.new("RGB", (S, S))
d = ImageDraw.Draw(img)
top, bot = (7, 12, 33), (27, 42, 92)
for y in range(S):
    t = y / S
    d.line([(0, y), (S, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)))
rnd = random.Random(4)
for _ in range(90):
    x, y, r = rnd.randrange(S), rnd.randrange(S), rnd.uniform(3, 9)
    d.ellipse([x - r, y - r, x + r, y + r], fill=(242, 246, 253))
# 家（外壁は雪、中は群青の床）
house = [150, 330, 874, 900]
d.rounded_rectangle([house[0] - 34, house[1] - 34, house[2] + 34, house[3] + 34], 60, fill=(201, 214, 239))
d.rectangle(house, fill=(34, 51, 107))
for y in range(house[1] + 60, house[3], 60):
    d.line([(house[0], y), (house[2], y)], fill=(44, 63, 124), width=4)
# 光（見張りの扇）
glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
g = ImageDraw.Draw(glow)
g.polygon([(760, 470), (330, 300), (330, 640)], fill=(255, 214, 107, 120))
glow = glow.filter(ImageFilter.GaussianBlur(6))
img.paste(glow, (0, 0), glow)
# 猫（右の見張り）
d.ellipse([700, 420, 860, 520], fill=(58, 63, 92))
d.ellipse([690, 430, 770, 510], fill=(58, 63, 92))
d.polygon([(700, 440), (690, 400), (735, 432)], fill=(58, 63, 92))
d.polygon([(700, 500), (690, 540), (735, 508)], fill=(58, 63, 92))
d.ellipse([705, 448, 725, 468], fill=(255, 214, 107)); d.ellipse([705, 472, 725, 492], fill=(255, 214, 107))
# 主人公（下でしのぶ影）
cx, cy = 440, 730
d.ellipse([cx - 150, cy - 70, cx - 20, cy + 80], fill=(232, 215, 174))
d.ellipse([cx - 110, cy - 110, cx + 110, cy + 110], fill=(16, 22, 52), outline=(242, 246, 253), width=12)
d.ellipse([cx - 78, cy - 78, cx + 82, cy + 82], outline=(224, 73, 60), width=30)
d.line([(cx - 50, cy + 50), (cx - 170, cy + 110)], fill=(224, 73, 60), width=30)
d.ellipse([cx + 45, cy - 45, cx + 75, cy - 15], fill=(242, 246, 253)); d.ellipse([cx + 45, cy + 15, cx + 75, cy + 45], fill=(242, 246, 253))
# 贈り物
d.rounded_rectangle([640, 700, 800, 840], 14, fill=(224, 73, 60))
d.rectangle([710, 700, 730, 840], fill=(255, 214, 107)); d.rectangle([640, 760, 800, 780], fill=(255, 214, 107))
# 屋根の窓の灯
for x in range(230, 820, 150):
    d.rounded_rectangle([x, 300, x + 70, 316], 6, fill=(255, 214, 107))
img.save(out)
print(out)
