"""킬비 애니메이션 스프라이트 시트를 만든다.

python3 tools/kilvi_anim_sheet.py  →  art/kilvi_anim.png

tools/kilvi_anim_src/의 동작별 PNG(가로 띠, 맨 왼쪽은 이름표)에서 프레임을 잘라
같은 크기 칸에 발끝 기준으로 맞춰 한 줄씩 붙인다. 줄 순서와 프레임 수는 ANIMS를 따르고,
kilvi_visual.gd의 ANIMS와 같아야 한다. 그림을 바꾸려면 src의 PNG만 바꾸고 다시 돌리면 된다.
"""
import os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tools", "kilvi_anim_src")
OUT = os.path.join(ROOT, "art", "kilvi_anim.png")

ANIMS = ["idle", "move", "run", "hurt", "die", "special"]
CELL_W, CELL_H = 160, 160
FOOT_Y = 150  # 칸 안에서 발끝(띠의 바닥선)이 오는 높이
MIN_W = 20    # 이보다 좁은 조각(반짝이 등)은 옆 프레임에 붙인다


def main_rows(a):
    """비어 있는 줄로 나뉜 세로 덩어리 중 픽셀이 가장 많은 것의 (위, 아래)."""
    filled = a.sum(1)
    runs, start = [], None
    for y, v in enumerate(filled):
        if v and start is None:
            start = y
        elif not v and start is not None:
            runs.append((start, y))
            start = None
    if start is not None:
        runs.append((start, len(filled)))
    return max(runs, key=lambda r: filled[r[0]:r[1]].sum())


def frames(name):
    im = Image.open(os.path.join(SRC, name + ".png")).convert("RGBA")
    a = np.array(im)[:, :, 3] > 20
    col = a.sum(0)
    segs, start = [], None
    for x, v in enumerate(col):
        if v and start is None:
            start = x
        elif not v and start is not None:
            segs.append([start, x])
            start = None
    if start is not None:
        segs.append([start, len(col)])
    segs = segs[1:]  # 이름표
    merged = []
    for s in segs:
        if s[1] - s[0] < MIN_W:
            if merged and s[0] - merged[-1][1] < 40:
                merged[-1][1] = s[1]
            continue
        merged.append(s)
    # 띠 아래쪽에 아랫줄 귀 끝이 조금씩 묻어 있다. 프레임마다 가장 큰 세로 덩어리만 남긴다
    crops = []
    for x0, x1 in merged:
        crop = im.crop((x0, 0, x1, im.height))
        y0, y1 = main_rows(np.array(crop)[:, :, 3] > 20)
        arr = np.array(crop)
        arr[:y0] = 0
        arr[y1:] = 0
        crops.append((Image.fromarray(arr), y1))
    base = max(y1 for _, y1 in crops)  # 띠 전체의 바닥선: 프레임끼리 높낮이(통통 튀기)를 그대로 둔다
    out = []
    for crop, _ in crops:
        ca = np.array(crop)[:, :, 3] > 20
        ys, xs = np.where(ca)
        # 아래쪽 몸통의 무게중심을 가운데로 (귀가 흔들려도 몸이 좌우로 떨리지 않게)
        low = ys > ys.min() + (ys.max() - ys.min()) * 0.45
        cx = xs[low].mean()
        out.append((crop, cx, base))
    return out


def main():
    sheet_frames = [frames(n) for n in ANIMS]
    cols = max(len(f) for f in sheet_frames)
    sheet = Image.new("RGBA", (CELL_W * cols, CELL_H * len(ANIMS)))
    for r, (name, fs) in enumerate(zip(ANIMS, sheet_frames)):
        for c, (crop, cx, base) in enumerate(fs):
            ox = c * CELL_W + round(CELL_W / 2 - cx)
            oy = r * CELL_H + FOOT_Y - base
            cell = Image.new("RGBA", sheet.size)
            cell.paste(crop, (ox, oy))
            # 칸 밖으로 넘친 부분은 잘라낸다
            mask = Image.new("L", sheet.size, 0)
            mask.paste(255, (c * CELL_W, r * CELL_H, (c + 1) * CELL_W, (r + 1) * CELL_H))
            sheet.paste(cell, (0, 0), Image.composite(cell, Image.new("RGBA", sheet.size), mask))
        print(f"{name}: {len(fs)} frames")
    sheet.save(OUT)
    print("->", OUT, sheet.size)


if __name__ == "__main__":
    main()
