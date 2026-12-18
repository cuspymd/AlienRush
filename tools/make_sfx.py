"""효과음 WAV를 만든다 (표준 라이브러리만 사용, 외부 음원 없음).

    python tools/make_sfx.py

assets/sfx/*.wav를 덮어쓴다. 소리를 바꾸려면 여기 값을 고치거나 같은 이름의 WAV로 바꿔 넣는다.
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 32000
OUT = Path(__file__).resolve().parent.parent / "assets" / "sfx"
rng = random.Random(7)


def silence(sec):
    return [0.0] * int(RATE * sec)


def tone(f0, f1, sec, shape="sine", attack=0.004, decay=5.0, vol=1.0, vib=0.0):
    """f0에서 f1로 미끄러지는 음. decay가 클수록 빨리 사라진다."""
    n = int(RATE * sec)
    out, ph = [], 0.0
    for i in range(n):
        t = i / n
        f = f0 * (f1 / f0) ** t * (1.0 + vib * math.sin(2 * math.pi * 14 * i / RATE))
        ph += f / RATE
        p = ph % 1.0
        if shape == "sine":
            s = math.sin(2 * math.pi * p)
        elif shape == "tri":
            s = 4 * abs(p - 0.5) - 1
        else:  # 부드러운 사각파 (홀수 배음 몇 개만)
            s = sum(math.sin(2 * math.pi * p * k) / k for k in (1, 3, 5))
        env = min(1.0, i / (RATE * attack)) * math.exp(-decay * t) * min(1.0, (n - i) / (RATE * 0.005))
        out.append(s * env * vol)
    return out


def noise(sec, lp0, lp1, hp=0.0, attack=0.002, decay=5.0, vol=1.0):
    """저역 통과 주파수가 lp0에서 lp1로 움직이는 잡음."""
    n = int(RATE * sec)
    out, low, base = [], 0.0, 0.0
    for i in range(n):
        t = i / n
        a = 1 - math.exp(-2 * math.pi * lp0 * (lp1 / lp0) ** t / RATE)
        low += a * (rng.uniform(-1, 1) - low)
        s = low
        if hp > 0:
            base += (1 - math.exp(-2 * math.pi * hp / RATE)) * (low - base)
            s = low - base
        env = min(1.0, i / (RATE * attack)) * math.exp(-decay * t) * min(1.0, (n - i) / (RATE * 0.005))
        out.append(s * env * vol)
    return out


def mix(*layers):
    """(시작 초, 소리) 묶음을 겹친다."""
    end = max(int(RATE * at) + len(s) for at, s in layers)
    out = [0.0] * end
    for at, s in layers:
        o = int(RATE * at)
        for i, v in enumerate(s):
            out[o + i] += v
    return out


def notes(freqs, step, sec, shape="tri", decay=4.0):
    return mix(*[(i * step, tone(f, f, sec, shape, decay=decay)) for i, f in enumerate(freqs)])


C5, D5, E5, G5, A5, C6, E6, G6 = 523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1318.5, 1568.0

# 이름: (소리, 최대 크기). 자주 나는 소리일수록 작게 만든다
SOUNDS = {
    # 무기
    "shoot_spread": (mix((0, tone(620, 260, 0.07, "tri", decay=5)), (0, noise(0.03, 5000, 1500, 600, vol=0.5))), 0.45),
    "shoot_laser": (tone(1500, 620, 0.08, "tri", decay=4), 0.4),
    "homing": (mix((0, noise(0.2, 900, 3200, 300, attack=0.03, decay=3)), (0, tone(300, 720, 0.16, "sine", decay=3, vol=0.5))), 0.5),
    "knife": (noise(0.13, 2500, 8000, 1800, attack=0.03, decay=4), 0.5),
    # 처치: 작은 음식은 뽁, 큰 음식은 바삭
    "pop": (tone(380, 1050, 0.075, "sine", decay=3), 0.6),
    "crunch": (mix(*[(i * 0.028, noise(0.04, 5200 - i * 700, 1500, 500, decay=5)) for i in range(4)],
                   (0, tone(260, 120, 0.12, "tri", decay=4, vol=0.5))), 0.7),
    "blast": (mix((0, noise(0.42, 3200, 180, decay=4.5)), (0, tone(170, 45, 0.36, "sine", decay=3.5, vol=1.1))), 0.85),
    "bomb": (mix((0, noise(0.95, 5000, 140, decay=3.5)), (0, tone(130, 30, 0.9, "sine", decay=3, vol=1.2)),
                 (0, tone(1400, 180, 0.4, "tri", decay=4, vol=0.35))), 0.95),
    # 건강한 몬스터
    "crate_hit": (tone(880, 700, 0.045, "tri", decay=5), 0.45),
    "crate_open": (mix((0, noise(0.09, 6000, 2000, 900, decay=5, vol=0.6)), (0.03, notes([G5, C6], 0.06, 0.14))), 0.65),
    "heal": (notes([E5, G5, C6, E6], 0.07, 0.28, "sine", 4), 0.65),
    # 아이템
    "pickup": (notes([A5, E6], 0.05, 0.12, "tri", 4), 0.6),
    "levelup": (notes([C5, E5, G5, C6], 0.06, 0.2, "square", 4), 0.6),
    "rush": (mix((0, notes([G5, C6, E6, G6], 0.05, 0.24, "square", 3.5)), (0, tone(300, 1400, 0.3, "tri", decay=2, vol=0.5))), 0.65),
    # 피해: 꿀꺽
    "eat": (mix((0, tone(330, 110, 0.13, "sine", decay=2)), (0.11, tone(240, 80, 0.17, "sine", decay=3)),
                (0, noise(0.06, 900, 300, decay=4, vol=0.5))), 0.9),
    "crumb": (noise(0.05, 3500, 1200, 700, decay=5), 0.55),
    "stun": (tone(520, 170, 0.42, "tri", decay=2.5, vib=0.12), 0.75),
    # 진행
    "wave": (notes([G5, G5, C6], 0.09, 0.16, "tri", 4), 0.6),
    "clear": (notes([C5, E5, G5, C6, G5, C6], 0.1, 0.32, "square", 4), 0.65),
    "victory": (mix((0, notes([C5, E5, G5, C6, E6, G6], 0.12, 0.4, "square", 3.5)),
                    (0.78, mix(*[(0, tone(f, f, 0.8, "tri", decay=3, vol=0.6)) for f in (C5, E5, G5, C6)]))), 0.7),
    "gameover": (mix(*[(i * 0.2, tone(f, f * 0.94, 0.34, "tri", decay=3, vib=0.01)) for i, f in enumerate((392, 349, 311, 233))]), 0.75),
    # 칼이 실제로 맞았을 때: 휙 하고 써는 소리 (다른 소리의 잡음이 바뀌지 않게 맨 뒤에 둔다)
    "knife_hit": (mix((0, noise(0.12, 3000, 9000, 1800, attack=0.02, decay=4)), (0.04, noise(0.07, 7000, 1200, 500, decay=5)),
                      (0.04, tone(1900, 1200, 0.16, "tri", decay=5, vol=0.35)), (0.04, tone(220, 90, 0.1, "sine", decay=4, vol=0.5))), 0.8),
}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (data, peak) in SOUNDS.items():
        top = max(abs(v) for v in data)
        pcm = [int(max(-1.0, min(1.0, v / top * peak)) * 32767) for v in data]
        with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(struct.pack(f"<{len(pcm)}h", *pcm))
        rms = math.sqrt(sum(v * v for v in pcm) / len(pcm)) / 32767
        print(f"{name:13s} {len(pcm) / RATE:.2f}s peak={max(map(abs, pcm)) / 32767:.2f} rms={rms:.2f}")


if __name__ == "__main__":
    main()
