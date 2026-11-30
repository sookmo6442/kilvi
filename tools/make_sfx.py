"""킬비 임시 효과음 만들기 (8비트 느낌의 합성음).
python3 tools/make_sfx.py 로 audio/sfx/*.wav 를 다시 만든다.
직접 만든 소리로 바꾸려면 같은 이름의 .wav 또는 .ogg 파일을 audio/sfx/ 에 넣으면 된다.
"""
import os
import wave
import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "audio", "sfx")
rng = np.random.default_rng(7)
rng2 = np.random.default_rng(11)


def t(sec):
    return np.arange(int(RATE * sec)) / RATE


def square(freq, x, duty=0.5):
    ph = np.cumsum(np.broadcast_to(freq, x.shape) / RATE) % 1.0
    return np.where(ph < duty, 1.0, -1.0)


def tri(freq, x):
    ph = np.cumsum(np.broadcast_to(freq, x.shape) / RATE) % 1.0
    return 4.0 * np.abs(ph - 0.5) - 1.0


def noise(x):
    return rng.uniform(-1, 1, x.shape)


def env(x, attack=0.005, decay=None):
    n = len(x)
    e = np.ones(n)
    a = max(1, int(RATE * attack))
    e[:a] = np.linspace(0, 1, a)
    if decay is None:
        e[a:] = np.linspace(1, 0, n - a) ** 2
    return e


def save(name, sig, vol=0.5):
    sig = np.clip(sig / max(1e-6, np.max(np.abs(sig))) * vol, -1, 1)
    data = (sig * 32767).astype("<i2").tobytes()
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)


def kill():
    # 짧은 "틱": 높은 음에서 빠르게 떨어지는 사각파 + 살짝 잡음
    x = t(0.07)
    f = np.linspace(900, 300, len(x))
    return (square(f, x, 0.25) * 0.7 + noise(x) * 0.3) * env(x, 0.002)


def levelup():
    # 올라가는 아르페지오 (도 미 솔 도)
    parts = []
    for f in [523, 659, 784, 1047]:
        x = t(0.07)
        parts.append(square(f, x, 0.5) * env(x, 0.003) * 0.9 + tri(f * 2, x) * 0.2 * env(x))
    x = t(0.22)
    parts.append((square(1047, x, 0.5) * 0.7 + square(1568, x, 0.25) * 0.3) * env(x, 0.003))
    return np.concatenate(parts)


def dash():
    # 휙: 걸러진 잡음이 커졌다 작아진다
    x = t(0.16)
    n = noise(x)
    k = 6
    n = np.convolve(n, np.ones(k) / k, mode="same")
    e = np.sin(np.linspace(0, np.pi, len(x))) ** 1.5
    sweep = square(np.linspace(300, 900, len(x)), x, 0.5) * 0.12
    return (n + sweep) * e


def boss():
    # 보스 등장: 낮은 북 두 번 + 낮게 울리는 경고음
    hits = []
    for f0 in [90, 70]:
        x = t(0.22)
        f = np.linspace(f0 * 1.8, f0, len(x))
        hits.append((tri(f, x) * 0.8 + noise(x) * 0.25 * np.exp(-x * 40)) * env(x, 0.002))
    x = t(0.7)
    horn = (square(110, x, 0.5) * 0.5 + square(116.5, x, 0.5) * 0.4 + tri(55, x) * 0.6)
    e = np.minimum(1, x / 0.05) * np.exp(-x * 2.2)
    return np.concatenate(hits + [horn * e])


def warn():
    # 돌진 예고: 짧게 두 번 올라가는 삐빅
    parts = []
    for f0 in [700, 950]:
        x = t(0.05)
        parts.append(square(np.linspace(f0, f0 * 1.3, len(x)), x, 0.5) * env(x, 0.002))
        parts.append(np.zeros(int(RATE * 0.015)))
    return np.concatenate(parts)


def hurt():
    # 킬비가 맞음: 낮게 떨어지는 짧은 소리
    x = t(0.12)
    f = np.linspace(400, 120, len(x))
    return (square(f, x, 0.5) * 0.6 + noise(x) * 0.4) * env(x, 0.002)


def sine(freq, x):
    return np.sin(2 * np.pi * np.cumsum(np.broadcast_to(freq, x.shape) / RATE))


def parry():
    # 패링 "팅": 높은 쇳소리(배음이 어긋난 사인파들이 길게 울림) + 맨 앞 짧은 딱 소리
    x = t(0.45)
    ring = sine(2350, x) * 1.0 + sine(3720, x) * 0.5 + sine(5480, x) * 0.3 + sine(1580, x) * 0.35
    ring *= np.exp(-x * 9.0)
    click = noise(x) * np.exp(-x * 300.0) * 0.8
    return ring + click


def tell():
    # 공격 예고 박자: 짧고 낮은 "똑"
    x = t(0.06)
    f = np.linspace(520, 380, len(x))
    return tri(f, x) * env(x, 0.002)


def lowpass(sig, k):
    return np.convolve(sig, np.ones(k) / k, mode="same")


def hit():
    # 적이 맞음 "퍽": 맨 앞 딱 소리 + 낮게 떨어지는 쿵 + 짧은 잡음
    x = t(0.09)
    thump = sine(np.linspace(220, 70, len(x)), x) * np.exp(-x * 35.0)
    crack = noise(x) * np.exp(-x * 160.0)
    body = lowpass(noise(x), 4) * np.exp(-x * 60.0) * 0.5
    return thump * 1.0 + crack * 0.7 + body


def crit():
    # 치명타 "깡": 퍽 + 높은 쇳소리 울림
    x = t(0.22)
    h = np.zeros(len(x))
    hh = hit()
    h[:len(hh)] = hh
    ring = (sine(1850, x) + sine(2780, x) * 0.5) * np.exp(-x * 18.0) * 0.45
    return h + ring


def boom():
    # 폭발 "쿵": 아주 낮은 쿵 + 걸러진 잡음이 길게 꺼진다
    x = t(0.4)
    thump = sine(np.linspace(110, 35, len(x)), x) * np.exp(-x * 9.0)
    rumble = lowpass(noise(x), 10) * np.exp(-x * 7.0) * 1.2
    crack = noise(x) * np.exp(-x * 80.0) * 0.5
    return thump + rumble + crack


def kill2():
    # 적 처치: 예전 "틱"에 낮은 "퐁" 터짐을 겹쳐 더 단단하게
    x = t(0.11)
    f = np.linspace(900, 300, len(x))
    # 다른 소리가 그대로 나오게 기존 잡음 순서(rng)는 건드리지 않고 따로 뽑는다
    n = rng2.uniform(-1, 1, x.shape)
    tick = (square(f, x, 0.25) * 0.5 + n * 0.25) * env(x, 0.002)
    pop = sine(np.linspace(320, 90, len(x)), x) * np.exp(-x * 30.0)
    return tick + pop * 0.9


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    kill()  # 예전 처치음: 잡음 순서를 맞추려고 만들기만 한다

    save("levelup", levelup(), 0.45)
    save("dash", dash(), 0.4)
    save("boss", boss(), 0.6)
    save("warn", warn(), 0.3)
    save("hurt", hurt(), 0.45)
    save("parry", parry(), 0.55)
    save("tell", tell(), 0.35)
    # 타격감 (0.25.10)
    save("kill", kill2(), 0.4)
    save("hit", hit(), 0.5)
    save("crit", crit(), 0.5)
    save("boom", boom(), 0.6)
    print("ok:", sorted(os.listdir(OUT)))
