"""킬비 도트 스프라이트 시트를 만든다.

python3 tools/kilvi_sprites.py  →  art/kilvi_sheet.png

한 칸은 48x72 픽셀, 오른쪽을 보는 모습. 발바닥이 (24, 68)에 오도록 그린다.
줄 0: 대기 4장 / 줄 1: 달리기 6장 / 줄 2: 대시 2장
줄 3~5: 같은 그림에 눈만 붉은 버전(기습 준비 상태)
"""
import math
import os

from PIL import Image, ImageDraw

FW, FH = 48, 72
FOOT_Y = 68
CX = 24

# 팔레트
OUT = (14, 12, 16, 255)        # 바깥 테두리
BLK = (34, 30, 38, 255)        # 검은 몸
BLK2 = (52, 47, 58, 255)       # 검은 몸 밝은 쪽
BLK_BACK = (24, 21, 27, 255)   # 뒤쪽 팔다리
HOOD = (226, 219, 204, 255)    # 후드·재킷
HOOD2 = (186, 177, 160, 255)   # 후드 그늘
LINE = (110, 100, 88, 255)     # 베이지 안쪽 선
LEG = (214, 207, 192, 255)     # 스타킹
LEG2 = (170, 162, 146, 255)    # 뒤쪽 스타킹
BAND = (242, 240, 234, 255)    # 붕대
BAND2 = (200, 196, 186, 255)
SPIKE = (205, 210, 218, 255)
SPIKE2 = (120, 126, 138, 255)
EYE = (255, 170, 30, 255)
EYE2 = (255, 214, 110, 255)
EYE_RED = (255, 52, 40, 255)
EYE_RED2 = (255, 150, 130, 255)
PUPIL = (120, 40, 10, 255)
FACE = (8, 7, 10, 255)


def leg(d, hip, knee, foot, front):
    """허벅지는 검은 반바지, 그 아래는 스타킹."""
    col = LEG if front else LEG2
    sh = BLK if front else BLK_BACK
    d.line([hip, knee], fill=col, width=4)
    d.line([knee, foot], fill=col, width=4)
    # 반바지: 허벅지 위쪽 2/3, 끝단은 털처럼 삐죽
    mid = ((hip[0] + knee[0] * 2) / 3, (hip[1] + knee[1] * 2) / 3)
    d.line([hip, mid], fill=sh, width=5)
    d.point((round(mid[0]) - 1, round(mid[1]) + 1), fill=sh)
    # 발
    fx, fy = foot
    d.rectangle([fx - 1, fy - 1, fx + 2, fy], fill=BLK if front else BLK_BACK)


def arm(d, shoulder, elbow, hand, front):
    sleeve = HOOD if front else HOOD2
    band = BAND if front else BAND2
    if front:
        d.line([shoulder, elbow], fill=LINE, width=5)
        d.line([elbow, hand], fill=LINE, width=4)
    d.line([shoulder, elbow], fill=sleeve, width=3)
    d.line([elbow, hand], fill=band, width=2)
    # 붕대 감은 줄무늬
    ex, ey = elbow
    hx, hy = hand
    for t in (0.35, 0.7):
        bx, by = ex + (hx - ex) * t, ey + (hy - ey) * t
        d.point((round(bx), round(by)), fill=BAND2 if front else LINE)
    hx, hy = hand
    d.rectangle([hx - 1, hy - 1, hx + 1, hy + 1], fill=BLK if front else BLK_BACK)


def ear(d, base, tip, width):
    """깃털처럼 끝이 들쭉날쭉한 긴 귀."""
    bx, by = base
    tx, ty = tip
    dx, dy = tx - bx, ty - by
    ln = math.hypot(dx, dy)
    nx, ny = -dy / ln, dx / ln
    pts = [
        (bx + nx * width * 0.5, by + ny * width * 0.5),
        (bx + dx * 0.55 + nx * width, by + dy * 0.55 + ny * width),
        (tx, ty),
        (bx + dx * 0.7 - nx * width * 0.6, by + dy * 0.7 - ny * width * 0.6),
        (bx + dx * 0.55 - nx * width * 1.2, by + dy * 0.55 - ny * width * 1.2),
        (bx + dx * 0.4 - nx * width * 0.7, by + dy * 0.4 - ny * width * 0.7),
        (bx - nx * width * 0.5, by - ny * width * 0.5),
    ]
    d.polygon(pts, fill=BLK)
    # 가운데 결 한 줄
    d.line([(bx + dx * 0.2, by + dy * 0.2), (bx + dx * 0.75, by + dy * 0.75)], fill=BLK2, width=1)


def outline(img):
    """빈 칸 중 그림에 닿은 곳을 테두리색으로 칠한다."""
    px = img.load()
    w, h = img.size
    marks = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] != 0:
                continue
            for ox, oy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + ox, y + oy
                if 0 <= xx < w and 0 <= yy < h and px[xx, yy][3] != 0 and px[xx, yy] != OUT:
                    marks.append((x, y))
                    break
    for p in marks:
        px[p] = OUT


def frame(pose, red=False):
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    by = pose.get("bob", 0)
    lean = pose.get("lean", 0)        # 상체를 앞으로 미는 정도(픽셀)
    ear_sw = pose.get("ear", 0)       # 귀가 뒤로 젖혀지는 정도

    sh_y = 36 + by
    hip_y = sh_y + 12
    hip_x = CX
    sh_x = CX + lean
    head_x = CX + 1 + lean + pose.get("head", 0)
    head_y = 26 + by

    def legp(key, x0):
        kx, ky, fx, fy = pose[key]
        return (x0, hip_y), (x0 + kx, hip_y + 10 + ky), (x0 + fx, FOOT_Y + fy)

    def armp(key, x0):
        ex, ey, hx, hy = pose[key]
        return (x0, sh_y + 1), (x0 + ex, sh_y + 6 + ey), (x0 + hx, sh_y + 12 + hy)

    # 귀 (머리 뒤, 바깥으로 벌어진다)
    ear(d, (head_x - 3, head_y - 6), (head_x - 16 - ear_sw, head_y - 24 + ear_sw), 2.8)
    ear(d, (head_x + 2, head_y - 6), (head_x + 11 - ear_sw * 2, head_y - 24 + ear_sw), 2.6)

    # 뒤쪽 팔·다리
    leg(d, *legp("back_leg", hip_x - 1), False)
    arm(d, *armp("back_arm", sh_x - 4), False)

    # 몸통: 손으로 찍은 템플릿. 아래(골반)는 고정, 위로 갈수록 lean만큼 앞으로 민다.
    pal = {"H": HOOD, "h": HOOD2, "l": LINE, "K": BLK, "k": BLK2, "S": SPIKE, "s": SPIKE2}
    rows = len(TORSO)
    for r, line in enumerate(TORSO):
        off = round(lean * (rows - 1 - r) / (rows - 1))
        for c, ch in enumerate(line):
            if ch in pal:
                img.putpixel((hip_x - 8 + c + off, sh_y - 3 + r), pal[ch])

    # 앞쪽 다리 + 허벅지 쿠나이
    hip, knee, foot = legp("front_leg", hip_x + 2)
    leg(d, hip, knee, foot, True)
    kx, ky = (hip[0] + knee[0]) // 2 + 2, (hip[1] + knee[1]) // 2 + 1
    d.line([(kx, ky), (kx, ky + 4)], fill=SPIKE2, width=1)
    img.putpixel((kx, ky - 1), SPIKE)

    # 후드 (뾰족한 꼭지 둘)
    hx, hy = head_x, head_y
    d.ellipse([hx - 7, hy - 7, hx + 6, hy + 6], fill=HOOD)
    d.polygon([(hx - 6, hy - 3), (hx - 6, hy - 10), (hx - 2, hy - 6)], fill=HOOD)
    d.polygon([(hx + 1, hy - 6), (hx + 5, hy - 10), (hx + 5, hy - 3)], fill=HOOD)
    d.arc([hx - 7, hy - 7, hx + 6, hy + 6], 100, 230, fill=HOOD2)
    # 얼굴 구멍 (오른쪽으로 치우친 검은 그림자)
    d.ellipse([hx - 3, hy - 4, hx + 6, hy + 6], fill=FACE)
    d.rectangle([hx + 4, hy - 2, hx + 6, hy + 4], fill=FACE)
    for p in ((hx - 4, hy + 2), (hx - 4, hy - 1), (hx + 1, hy + 6), (hx + 4, hy + 6)):
        img.putpixel(p, FACE)
    # 눈: 앞눈은 큰 마름모, 먼눈은 좁은 마름모
    ec, ec2 = (EYE_RED, EYE_RED2) if red else (EYE, EYE2)
    ex, ey = hx, hy
    # 앞눈: 3x5 세로 마름모 + 가운데 세로 동공
    d.polygon([(ex, ey - 2), (ex + 1, ey - 1), (ex + 1, ey + 1), (ex, ey + 2), (ex - 1, ey + 1), (ex - 1, ey - 1)], fill=ec)
    img.putpixel((ex - 1, ey - 1), ec2)
    img.putpixel((ex, ey), PUPIL)
    # 먼눈: 좁은 세로 줄
    ex = hx + 4
    d.line([(ex, ey - 1), (ex, ey + 1)], fill=ec)
    img.putpixel((ex + 1, ey), ec)
    # 먼눈 아래로 이어지는 주황 흉터
    img.putpixel((hx + 3, hy + 3), ec)
    img.putpixel((hx + 3, hy + 4), ec)

    # 앞쪽 팔
    arm(d, *armp("front_arm", sh_x + 5), True)

    outline(img)
    return img


TORSO = [
    "......hHHHh.....",
    "...Ss.hHHHh.sS..",
    ".....sHHHHHs....",
    "...hHHHHHHlHHH..",
    "..hHHHHHHKlHHHH.",
    "..hHHHHHKKlHHHH.",
    "..hhHHHKKKKlHHH.",
    "...hhhKKKKKklH..",
    ".....KKKKKkK....",
    ".....KKKKkK.....",
    ".....KKKKkK.....",
    "....KKKKKkKK....",
    "...KKKKKKKkKK...",
    "..KKKKKKKKKkKK..",
    "..KKKKKKKKKKKK..",
    "...KKKKKKKKKK...",
]

# 다리: (무릎 dx, 무릎 dy, 발 dx, 발 dy) / 팔: (팔꿈치 dx, dy, 손 dx, dy)
IDLE = []
for i in range(4):
    b = [0, 0, 1, 1][i]
    IDLE.append({
        "bob": b, "ear": [0, 1, 1, 0][i],
        "front_leg": (1, 0, 2, 0 - b), "back_leg": (-1, 0, -2, 0 - b),
        "front_arm": (1, -b, 2, -b), "back_arm": (-1, -b, -1, -b),
    })

# 달리기 한 바퀴(6장). 뒷다리는 반 바퀴 늦다.
LEG_CYCLE = [(3, 0, 5, 0), (1, 0, 1, 0), (-1, 0, -4, 0), (-1, -1, -6, -3), (2, -3, -2, -4), (4, -3, 3, -2)]
ARM_CYCLE = [(-2, 0, -4, -1), (0, 0, -1, 0), (2, -1, 3, -2), (3, -2, 5, -3), (1, -1, 2, -1), (-1, 0, -2, -1)]
RUN = []
for i in range(6):
    j = (i + 3) % 6
    RUN.append({
        "bob": [1, 0, 0, 1, 0, 0][i], "lean": 2, "ear": 2,
        "front_leg": LEG_CYCLE[i], "back_leg": LEG_CYCLE[j],
        "front_arm": ARM_CYCLE[i], "back_arm": ARM_CYCLE[j],
    })

DASH = [
    {"bob": 2, "lean": 5, "ear": 5, "head": 1,
     "front_leg": (4, -3, 3, -4), "back_leg": (-5, -1, -10, -2),
     "front_arm": (-3, -2, -7, -3), "back_arm": (-4, -3, -9, -5)},
    {"bob": 2, "lean": 5, "ear": 6, "head": 1,
     "front_leg": (4, -2, 4, -3), "back_leg": (-5, 0, -11, -1),
     "front_arm": (-4, -2, -8, -2), "back_arm": (-5, -3, -10, -4)},
]

ROWS = [IDLE, RUN, DASH]


def main():
    cols = max(len(r) for r in ROWS)
    sheet = Image.new("RGBA", (FW * cols, FH * len(ROWS) * 2), (0, 0, 0, 0))
    for red in (False, True):
        for ri, row in enumerate(ROWS):
            for fi, pose in enumerate(row):
                y = (ri + (len(ROWS) if red else 0)) * FH
                sheet.paste(frame(pose, red), (fi * FW, y))
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = os.path.join(root, "art", "kilvi_sheet.png")
    sheet.save(out)
    print(out, sheet.size)


if __name__ == "__main__":
    main()
