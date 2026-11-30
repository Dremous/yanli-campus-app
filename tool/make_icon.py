#!/usr/bin/env python3
"""纯代码绘制「烟理校园」客户端图标。

不依赖字体、不调用生图模型：蓝紫渐变底 + 白色圆角卡片 +
校园主楼剪影（三角山墙、立柱、台阶）+ 珊瑚色朝阳。
输出 assets/app-icon.png（1024×1024），再由 flutter_launcher_icons
派生 Windows ico、macOS icns、Android mipmap 与 iOS AppIcon。
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 1024          # 设计尺寸
SS = 4            # 超采样倍数，保证边缘干净
W = S * SS

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, 'assets')

# 配色
BG_TOP = (47, 75, 255)       # #2F4BFF
BG_BOTTOM = (108, 59, 255)   # #6C3BFF
CARD = (255, 255, 255, 255)
BLUE = (47, 75, 255, 255)
BLUE_DARK = (38, 58, 190, 255)
CORAL = (255, 107, 90, 255)

CARD_X0, CARD_Y0, CARD_X1, CARD_Y1 = 160, 160, 864, 864
CARD_R = 120


def px(v):
    return int(round(v * SS))


def gradient():
    x, y = np.meshgrid(np.linspace(0, 1, W), np.linspace(0, 1, W))
    t = ((x + y) / 2)[..., None]
    c1 = np.array(BG_TOP, dtype=np.float32)
    c2 = np.array(BG_BOTTOM, dtype=np.float32)
    arr = c1 + (c2 - c1) * t
    img = Image.fromarray(arr.astype(np.uint8), 'RGB').convert('RGBA')

    # 左上柔光，避免纯渐变发闷
    glow = Image.new('L', (W, W), 0)
    d = ImageDraw.Draw(glow)
    d.ellipse([px(-260), px(-300), px(620), px(560)], fill=70)
    glow = glow.filter(ImageFilter.GaussianBlur(px(120)))
    white = Image.new('RGBA', (W, W), (255, 255, 255, 0))
    white.putalpha(glow)
    return Image.alpha_composite(img, white)


def build():
    img = gradient()

    # 卡片投影
    shadow = Image.new('RGBA', (W, W), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle(
        [px(CARD_X0), px(CARD_Y0 + 28), px(CARD_X1), px(CARD_Y1 + 28)],
        radius=px(CARD_R), fill=(24, 30, 90, 90),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(px(44)))
    img = Image.alpha_composite(img, shadow)

    d = ImageDraw.Draw(img)
    # 白色卡片
    d.rounded_rectangle(
        [px(CARD_X0), px(CARD_Y0), px(CARD_X1), px(CARD_Y1)],
        radius=px(CARD_R), fill=CARD,
    )

    # 朝阳（画在建筑后面）
    d.ellipse(
        [px(634), px(284), px(762), px(412)],
        fill=CORAL,
    )

    # 三角山墙
    d.polygon(
        [(px(238), px(474)), (px(512), px(322)), (px(786), px(474))],
        fill=BLUE,
    )
    # 山墙下的横梁
    d.rounded_rectangle(
        [px(226), px(466), px(798), px(496)],
        radius=px(12), fill=BLUE_DARK,
    )

    # 主楼
    d.rounded_rectangle(
        [px(294), px(496), px(730), px(690)],
        radius=px(10), fill=BLUE,
    )

    # 四根白色立柱
    for cx in (368, 456, 544, 632):
        d.rounded_rectangle(
            [px(cx - 22), px(530), px(cx + 22), px(656)],
            radius=px(8), fill=CARD,
        )

    # 中央门洞
    d.rounded_rectangle(
        [px(480), px(582), px(544), px(690)],
        radius=px(16), fill=BLUE_DARK,
    )

    # 三级台阶
    for i, (x0, y0, x1, y1) in enumerate((
        (272, 690, 752, 712),
        (252, 712, 772, 734),
        (232, 734, 792, 756),
    )):
        d.rounded_rectangle(
            [px(x0), px(y0), px(x1), px(y1)],
            radius=px(8), fill=BLUE if i == 0 else BLUE_DARK,
        )

    # 顶部小旗，避免整块过于对称
    d.line([px(512), px(322), px(512), px(270)], fill=BLUE_DARK, width=px(6))
    d.polygon(
        [(px(514), px(276)), (px(572), px(294)), (px(514), px(312))],
        fill=CORAL,
    )

    return img


def main():
    master = build()
    base = master.resize((S, S), Image.LANCZOS)
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, 'app-icon.png')
    base.save(path, 'PNG')
    print(path, base.size)


if __name__ == '__main__':
    main()
