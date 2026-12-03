#!/usr/bin/env python3
"""
Generate assets/font_mono.bin for assembly-ui:
A JetBrains-Mono-inspired fixed-advance monospace bitmap atlas (8x16, 16x32, 24x48).

Binary layout matches assets/font.bin:
  - Bytes   0..127 : scale 1 advance widths (8px for all glyphs 32..136)
  - Bytes 128..255 : scale 2 advance widths (16px)
  - Bytes 256..383 : scale 3 advance widths (24px)
  - Offset     384 : scale 1 bitmaps (105 glyphs * 16x16 bytes)
  - Offset   27264 : scale 2 bitmaps (105 glyphs * 32x32 bytes)
  - Offset  134784 : scale 3 bitmaps (105 glyphs * 48x48 bytes)
Total size: 376,704 bytes.
"""

import math
import os
import sys

ADV_BASE = 8
NUM_GLYPHS = 105  # ASCII 32..126 + custom UI glyphs 127..136


def sd_seg(px, py, x1, y1, x2, y2, r):
    vx, vy = x2 - x1, y2 - y1
    wx, wy = px - x1, py - y1
    l2 = vx * vx + vy * vy
    if l2 <= 1e-12:
        return math.hypot(wx, wy) - r
    t = max(0.0, min(1.0, (wx * vx + wy * vy) / l2))
    dx = wx - t * vx
    dy = wy - t * vy
    return math.hypot(dx, dy) - r


def sd_box(px, py, x0, y0, x1, y1, rad=0.0):
    cx = 0.5 * (x0 + x1)
    cy = 0.5 * (y0 + y1)
    hx = 0.5 * (x1 - x0) - rad
    hy = 0.5 * (y1 - y0) - rad
    dx = abs(px - cx) - max(0.0, hx)
    dy = abs(py - cy) - max(0.0, hy)
    out = math.hypot(max(dx, 0.0), max(dy, 0.0))
    inside = min(max(dx, dy), 0.0)
    return out + inside - rad


def sd_superellipse_ring(px, py, cx, cy, rx, ry, half_t, power=2.6):
    # Normalized gradient approximation for uniform stroke thickness on superellipse
    ux = (px - cx) / rx
    uy = (py - cy) / ry
    ax = abs(ux)
    ay = abs(uy)
    if ax < 1e-9 and ay < 1e-9:
        return min(rx, ry) - half_t
    f = (ax ** power + ay ** power) ** (1.0 / power)
    # Approximate gradient magnitude of f wrt (px, py)
    s = ax ** power + ay ** power
    if s < 1e-12:
        grad = 1.0 / min(rx, ry)
    else:
        df_dux = (ax ** (power - 1.0)) * (s ** (1.0 / power - 1.0))
        df_duy = (ay ** (power - 1.0)) * (s ** (1.0 / power - 1.0))
        grad = math.hypot(df_dux / rx, df_duy / ry)
    dist = abs(f - 1.0) / max(grad, 1e-6)
    return dist - half_t


def sample_superellipse_arc(cx, cy, rx, ry, a0_deg, a1_deg, power=2.6, steps=20):
    """Sample points along a superellipse arc monotonically from a0_deg to a1_deg."""
    a0 = a0_deg
    a1 = a1_deg
    while a1 < a0:
        a1 += 360.0
    pts = []
    for i in range(steps + 1):
        rad = math.radians(a0 + (a1 - a0) * (i / steps))
        c, s = math.cos(rad), math.sin(rad)
        k = (abs(c) ** power + abs(s) ** power) ** (-1.0 / power)
        pts.append((cx + rx * k * c, cy + ry * k * s))
    return pts


def sd_polyline(px, py, pts, half_t):
    best = 1e6
    for i in range(len(pts) - 1):
        x1, y1 = pts[i]
        x2, y2 = pts[i + 1]
        d = sd_seg(px, py, x1, y1, x2, y2, half_t)
        if d < best:
            best = d
    return best


class ShapeBuilder:
    """Builds an SDF evaluator for a single glyph in 8x16 design coordinates."""
    def __init__(self, half_stroke=0.52):
        self.r = half_stroke
        self.ops = []

    def add(self, fn):
        self.ops.append(("add", fn))

    def sub(self, fn):
        self.ops.append(("sub", fn))

    def seg(self, x1, y1, x2, y2, r=None):
        rr = self.r if r is None else r
        self.add(lambda px, py: sd_seg(px, py, x1, y1, x2, y2, rr))

    def bar(self, x0, y0, x1, y1, rad=0.12):
        self.add(lambda px, py: sd_box(px, py, x0, y0, x1, y1, rad))

    def cut_box(self, x0, y0, x1, y1):
        self.sub(lambda px, py: sd_box(px, py, x0, y0, x1, y1, 0.0))

    def dot(self, cx, cy, r=None):
        rr = self.r * 1.15 if r is None else r
        self.add(lambda px, py: math.hypot(px - cx, py - cy) - rr)

    def ring(self, cx, cy, rx, ry, r=None, power=2.7):
        rr = self.r if r is None else r
        self.add(lambda px, py: sd_superellipse_ring(px, py, cx, cy, rx, ry, rr, power))

    def arc(self, cx, cy, rx, ry, a0, a1, r=None, power=2.7):
        rr = self.r if r is None else r
        pts = sample_superellipse_arc(cx, cy, rx, ry, a0, a1, power, steps=22)
        self.add(lambda px, py, p=pts, rad=rr: sd_polyline(px, py, p, rad))

    def eval(self, px, py):
        d = 1e6
        for kind, fn in self.ops:
            val = fn(px, py)
            if kind == "add":
                if val < d:
                    d = val
            else:
                if -val > d:
                    d = -val
        return d


# Design-space vertical metrics (0..16 cell, 0..8 advance)
CAP_T = 2.5
X_T = 4.6
BASE = 11.7
DESC = 14.1
MID_CAP = 0.5 * (CAP_T + BASE)  # 7.1
MID_X = 0.5 * (X_T + BASE)      # 8.15


def build_glyph(gid, half_stroke):
    g = ShapeBuilder(half_stroke)
    ch = chr(gid) if 32 <= gid <= 126 else ""

    # Left/right stroke centers for standard 6-unit-wide glyphs in [0..8]
    L = 1.5
    R = 6.5
    C = 4.0

    if ch == " ":
        return g

    # -------------------- Punctuation & Symbols --------------------
    elif ch == "!":
        g.seg(C, CAP_T, C, BASE - 2.3)
        g.dot(C, BASE - 0.15, 0.68)

    elif ch == '"':
        g.seg(2.8, CAP_T - 0.1, 2.8, CAP_T + 2.4, 0.48)
        g.seg(5.2, CAP_T - 0.1, 5.2, CAP_T + 2.4, 0.48)

    elif ch == "#":
        g.seg(2.7, CAP_T + 0.2, 2.0, BASE - 0.2, 0.48)
        g.seg(6.0, CAP_T + 0.2, 5.3, BASE - 0.2, 0.48)
        g.seg(0.9, 5.5, 7.1, 5.5, 0.48)
        g.seg(0.6, 8.7, 6.8, 8.7, 0.48)

    elif ch == "$":
        g.seg(C, CAP_T - 1.0, C, BASE + 1.0, 0.44)
        g.arc(C, 5.05, 2.25, 1.95, 165, 345, 0.48)
        g.arc(C, 9.15, 2.25, 1.95, -15, 165, 0.48)
        g.seg(2.05, 5.75, 5.95, 8.45, 0.48)

    elif ch == "%":
        g.ring(2.15, 4.35, 1.25, 1.55, 0.45, 2.4)
        g.ring(5.85, 9.85, 1.25, 1.55, 0.45, 2.4)
        g.seg(6.4, CAP_T + 0.1, 1.6, BASE - 0.1, 0.48)

    elif ch == "&":
        g.ring(3.6, 4.45, 1.6, 1.75, 0.48, 2.4)
        g.arc(3.65, 9.35, 2.25, 2.3, 60, 270, 0.48, 2.5)
        g.seg(2.5, 5.9, 6.65, BASE - 0.05, 0.48)
        g.seg(6.45, 8.0, 4.85, 11.4, 0.46)

    elif ch == "'":
        g.seg(C, CAP_T - 0.1, C - 0.25, CAP_T + 2.5, 0.48)

    elif ch == "(":
        g.arc(5.9, MID_CAP, 3.0, 5.5, 125, 235, 0.50, 2.2)

    elif ch == ")":
        g.arc(2.1, MID_CAP, 3.0, 5.5, -55, 55, 0.50, 2.2)

    elif ch == "*":
        cy = 5.4
        rad = 2.25
        g.seg(C, cy - rad, C, cy + rad, 0.44)
        dx, dy = rad * 0.866, rad * 0.5
        g.seg(C - dx, cy - dy, C + dx, cy + dy, 0.44)
        g.seg(C - dx, cy + dy, C + dx, cy - dy, 0.44)

    elif ch == "+":
        g.seg(1.2, MID_X - 0.4, 6.8, MID_X - 0.4)
        g.seg(C, MID_X - 3.2, C, MID_X + 2.4)

    elif ch == ",":
        g.dot(C + 0.1, BASE - 0.2, 0.66)
        g.seg(C + 0.25, BASE - 0.1, C - 0.7, BASE + 1.9, 0.45)

    elif ch == "-":
        g.seg(1.6, MID_X - 0.4, 6.4, MID_X - 0.4)

    elif ch == ".":
        g.dot(C, BASE - 0.15, 0.70)

    elif ch == "/":
        g.seg(6.1, CAP_T - 0.3, 1.9, BASE + 0.4)

    elif ch == ":":
        g.dot(C, 6.1, 0.68)
        g.dot(C, BASE - 0.15, 0.68)

    elif ch == ";":
        g.dot(C, 6.1, 0.68)
        g.dot(C + 0.1, BASE - 0.2, 0.66)
        g.seg(C + 0.25, BASE - 0.1, C - 0.7, BASE + 1.9, 0.45)

    elif ch == "<":
        g.seg(6.3, 4.6, 1.6, 7.6)
        g.seg(1.6, 7.6, 6.3, 10.6)

    elif ch == "=":
        g.seg(1.3, 6.2, 6.7, 6.2)
        g.seg(1.3, 9.2, 6.7, 9.2)

    elif ch == ">":
        g.seg(1.7, 4.6, 6.4, 7.6)
        g.seg(6.4, 7.6, 1.7, 10.6)

    elif ch == "?":
        g.arc(C, 4.55, 2.35, 2.05, 175, 40)
        g.seg(5.85, 5.75, C, 7.8)
        g.seg(C, 7.8, C, 9.3)
        g.dot(C, BASE - 0.15, 0.68)

    elif ch == "@":
        g.arc(C, MID_CAP + 0.2, 2.95, 4.35, 25, 345, 0.45, 2.5)
        g.ring(3.85, MID_CAP + 0.4, 1.35, 1.85, 0.43, 2.4)
        g.seg(5.2, MID_CAP - 1.45, 5.2, MID_CAP + 2.0, 0.43)
        g.arc(6.0, MID_CAP + 1.6, 0.9, 0.95, 0, 170, 0.43, 2.2)

    elif ch == "[":
        g.seg(3.1, CAP_T - 0.3, 3.1, BASE + 1.3)
        g.seg(3.1, CAP_T - 0.3, 5.6, CAP_T - 0.3)
        g.seg(3.1, BASE + 1.3, 5.6, BASE + 1.3)

    elif ch == "\\":
        g.seg(1.9, CAP_T - 0.3, 6.1, BASE + 0.4)

    elif ch == "]":
        g.seg(4.9, CAP_T - 0.3, 4.9, BASE + 1.3)
        g.seg(2.4, CAP_T - 0.3, 4.9, CAP_T - 0.3)
        g.seg(2.4, BASE + 1.3, 4.9, BASE + 1.3)

    elif ch == "^":
        g.seg(1.8, 6.0, C, 2.8)
        g.seg(C, 2.8, 6.2, 6.0)

    elif ch == "_":
        g.seg(0.8, BASE + 1.5, 7.2, BASE + 1.5)

    elif ch == "`":
        g.seg(3.1, 2.2, 4.9, 4.2, 0.48)

    elif ch == "{":
        g.arc(4.9, 4.2, 1.3, 2.0, 180, 270, 0.48)
        g.seg(3.6, 4.2, 3.6, 6.4, 0.48)
        g.seg(3.6, 6.4, 2.2, 7.5, 0.48)
        g.seg(2.2, 7.5, 3.6, 8.6, 0.48)
        g.seg(3.6, 8.6, 3.6, 10.8, 0.48)
        g.arc(4.9, 10.8, 1.3, 2.0, 90, 180, 0.48)

    elif ch == "|":
        g.seg(C, CAP_T - 0.5, C, BASE + 1.6, 0.50)

    elif ch == "}":
        g.arc(3.1, 4.2, 1.3, 2.0, 270, 360, 0.48)
        g.seg(4.4, 4.2, 4.4, 6.4, 0.48)
        g.seg(4.4, 6.4, 5.8, 7.5, 0.48)
        g.seg(5.8, 7.5, 4.4, 8.6, 0.48)
        g.seg(4.4, 8.6, 4.4, 10.8, 0.48)
        g.arc(3.1, 10.8, 1.3, 2.0, 0, 90, 0.48)

    elif ch == "~":
        g.arc(2.5, 8.0, 1.55, 1.25, 195, 345, 0.48, 2.2)
        g.arc(5.5, 7.7, 1.55, 1.25, 15, 165, 0.48, 2.2)

    # -------------------- Digits 0..9 --------------------
    elif ch == "0":
        # JetBrains Mono dotted zero
        g.ring(C, MID_CAP, 2.55, 4.6, power=2.8)
        g.dot(C, MID_CAP, 0.68)

    elif ch == "1":
        g.seg(4.4, CAP_T, 4.4, BASE)
        g.seg(2.0, 4.4, 4.4, CAP_T)
        g.seg(1.7, BASE, 6.4, BASE)

    elif ch == "2":
        g.arc(C, 4.7, 2.45, 2.2, 185, 30)
        g.seg(6.3, 5.7, 1.6, BASE)
        g.seg(1.6, BASE, 6.5, BASE)

    elif ch == "3":
        g.arc(3.9, 4.65, 2.45, 2.15, 200, 90)
        g.seg(3.1, 6.8, 4.5, 6.8)
        g.arc(3.9, 9.25, 2.55, 2.45, -85, 160)

    elif ch == "4":
        g.seg(5.5, CAP_T, 5.5, BASE)
        g.seg(5.5, CAP_T, 1.35, 8.85)
        g.seg(1.35, 8.85, 6.75, 8.85)

    elif ch == "5":
        g.seg(2.0, CAP_T, 6.3, CAP_T)
        g.seg(2.0, CAP_T, 1.85, 6.6)
        g.arc(4.0, 9.0, 2.45, 2.7, -125, 155)

    elif ch == "6":
        g.arc(4.15, MID_CAP, 2.6, 4.6, 100, 315)
        g.ring(4.1, 9.1, 2.45, 2.6, power=2.6)

    elif ch == "7":
        g.seg(1.4, CAP_T, 6.6, CAP_T)
        g.seg(6.6, CAP_T, 2.9, BASE)

    elif ch == "8":
        g.ring(C, 4.65, 2.25, 2.15, power=2.6)
        g.ring(C, 9.25, 2.5, 2.45, power=2.6)

    elif ch == "9":
        g.ring(3.9, 5.05, 2.4, 2.55, power=2.6)
        g.arc(3.85, MID_CAP, 2.6, 4.6, -80, 135)

    # -------------------- Uppercase A..Z --------------------
    elif ch == "A":
        g.seg(C, CAP_T, 1.25, BASE)
        g.seg(C, CAP_T, 6.75, BASE)
        g.seg(2.15, 8.7, 5.85, 8.7)

    elif ch == "B":
        g.seg(L, CAP_T, L, BASE)
        g.seg(L, CAP_T, 4.2, CAP_T)
        g.arc(4.2, 4.65, 2.25, 2.15, -90, 90)
        g.seg(L, 6.8, 4.3, 6.8)
        g.arc(4.3, 9.25, 2.4, 2.45, -90, 90)
        g.seg(L, BASE, 4.3, BASE)

    elif ch == "C":
        g.arc(4.25, MID_CAP, 2.75, 4.6, 45, 315, power=2.8)

    elif ch == "D":
        g.seg(L, CAP_T, L, BASE)
        g.seg(L, CAP_T, 3.6, CAP_T)
        g.seg(L, BASE, 3.6, BASE)
        g.arc(3.6, MID_CAP, 3.05, 4.6, -90, 90, power=2.8)

    elif ch == "E":
        g.seg(1.7, CAP_T, 1.7, BASE)
        g.seg(1.7, CAP_T, 6.5, CAP_T)
        g.seg(1.7, 6.95, 5.8, 6.95)
        g.seg(1.7, BASE, 6.5, BASE)

    elif ch == "F":
        g.seg(1.8, CAP_T, 1.8, BASE)
        g.seg(1.8, CAP_T, 6.5, CAP_T)
        g.seg(1.8, 7.05, 5.8, 7.05)

    elif ch == "G":
        g.arc(4.2, MID_CAP, 2.65, 4.6, 5, 325, power=2.8)
        g.seg(4.4, 7.4, 6.8, 7.4)
        g.seg(6.8, 7.4, 6.8, BASE)

    elif ch == "H":
        g.seg(L, CAP_T, L, BASE)
        g.seg(R, CAP_T, R, BASE)
        g.seg(L, 7.0, R, 7.0)

    elif ch == "I":
        g.seg(C, CAP_T, C, BASE)
        g.seg(2.0, CAP_T, 6.0, CAP_T)
        g.seg(2.0, BASE, 6.0, BASE)

    elif ch == "J":
        g.seg(5.6, CAP_T, 5.6, 9.3)
        g.arc(3.6, 9.2, 2.0, 2.5, 0, 175)
        g.seg(3.2, CAP_T, 6.4, CAP_T)

    elif ch == "K":
        g.seg(L, CAP_T, L, BASE)
        g.seg(6.6, CAP_T, L + 0.1, 7.8)
        g.seg(3.1, 6.3, 6.7, BASE)

    elif ch == "L":
        g.seg(1.8, CAP_T, 1.8, BASE)
        g.seg(1.8, BASE, 6.5, BASE)

    elif ch == "M":
        g.seg(1.25, CAP_T, 1.25, BASE)
        g.seg(6.75, CAP_T, 6.75, BASE)
        g.seg(1.25, CAP_T, C, 9.0, 0.48)
        g.seg(6.75, CAP_T, C, 9.0, 0.48)

    elif ch == "N":
        g.seg(L, CAP_T, L, BASE)
        g.seg(R, CAP_T, R, BASE)
        g.seg(L, CAP_T, R, BASE, 0.48)

    elif ch == "O":
        g.ring(C, MID_CAP, 2.65, 4.6, power=2.8)

    elif ch == "P":
        g.seg(L, CAP_T, L, BASE)
        g.seg(L, CAP_T, 4.3, CAP_T)
        g.seg(L, 7.4, 4.3, 7.4)
        g.arc(4.3, 4.95, 2.35, 2.45, -90, 90)

    elif ch == "Q":
        g.ring(C, MID_CAP, 2.65, 4.6, power=2.8)
        g.seg(4.4, 9.3, 6.85, BASE + 1.35)

    elif ch == "R":
        g.seg(L, CAP_T, L, BASE)
        g.seg(L, CAP_T, 4.3, CAP_T)
        g.seg(L, 7.2, 4.3, 7.2)
        g.arc(4.3, 4.85, 2.35, 2.35, -90, 90)
        g.seg(4.3, 7.2, 6.7, BASE)

    elif ch == "S":
        g.arc(C, 4.75, 2.45, 2.25, 165, 345)
        g.arc(C, 9.45, 2.55, 2.25, -15, 165)
        g.seg(1.75, 5.75, 6.25, 8.45)

    elif ch == "T":
        g.seg(1.0, CAP_T, 7.0, CAP_T)
        g.seg(C, CAP_T, C, BASE)

    elif ch == "U":
        g.seg(L, CAP_T, L, 9.1)
        g.seg(R, CAP_T, R, 9.1)
        g.arc(C, 9.0, 2.5, 2.7, 0, 180)

    elif ch == "V":
        g.seg(1.25, CAP_T, C, BASE)
        g.seg(6.75, CAP_T, C, BASE)

    elif ch == "W":
        g.seg(0.95, CAP_T, 2.3, BASE, 0.48)
        g.seg(2.3, BASE, C, 5.5, 0.46)
        g.seg(C, 5.5, 5.7, BASE, 0.46)
        g.seg(7.05, CAP_T, 5.7, BASE, 0.48)

    elif ch == "X":
        g.seg(1.3, CAP_T, 6.7, BASE)
        g.seg(6.7, CAP_T, 1.3, BASE)

    elif ch == "Y":
        g.seg(1.3, CAP_T, C, 7.4)
        g.seg(6.7, CAP_T, C, 7.4)
        g.seg(C, 7.4, C, BASE)

    elif ch == "Z":
        g.seg(1.3, CAP_T, 6.7, CAP_T)
        g.seg(6.7, CAP_T, 1.3, BASE)
        g.seg(1.3, BASE, 6.7, BASE)

    # -------------------- Lowercase a..z (Tall JetBrains Mono x-height) --------------------
    elif ch == "a":
        # Double-story JetBrains-Mono 'a'
        g.arc(3.9, 6.1, 2.25, 1.5, 195, 360)
        g.seg(6.15, 6.1, 6.15, BASE)
        g.arc(3.8, 9.7, 2.35, 2.0, 50, 325, power=2.5)
        g.seg(3.8, 7.7, 6.15, 7.7)

    elif ch == "b":
        g.seg(1.6, CAP_T, 1.6, BASE)
        g.ring(4.1, MID_X, 2.45, 3.55, power=2.6)

    elif ch == "c":
        g.arc(4.35, MID_X, 2.65, 3.55, 45, 315, power=2.7)

    elif ch == "d":
        g.seg(6.4, CAP_T, 6.4, BASE)
        g.ring(3.9, MID_X, 2.45, 3.55, power=2.6)

    elif ch == "e":
        g.arc(4.15, MID_X, 2.55, 3.55, 35, 360, power=2.7)
        g.seg(1.6, 8.05, 6.65, 8.05)

    elif ch == "f":
        g.arc(5.1, 4.15, 1.7, 1.65, 180, 335)
        g.seg(3.4, 4.15, 3.4, BASE)
        g.seg(1.5, 5.4, 6.0, 5.4)

    elif ch == "g":
        g.ring(3.95, 7.95, 2.35, 3.35, power=2.6)
        g.seg(6.3, X_T, 6.3, 12.1)
        g.arc(3.95, 12.0, 2.35, 2.1, 15, 160)

    elif ch == "h":
        g.seg(L, CAP_T, L, BASE)
        g.arc(4.0, 7.0, 2.4, 2.4, 185, 360, power=2.4)
        g.seg(6.4, 7.0, 6.4, BASE)

    elif ch == "i":
        g.dot(4.1, 2.35, 0.64)
        g.seg(2.3, X_T, 4.1, X_T)
        g.seg(4.1, X_T, 4.1, BASE)
        g.seg(2.1, BASE, 5.9, BASE)

    elif ch == "j":
        g.dot(4.8, 2.35, 0.65)
        g.seg(2.6, X_T, 4.8, X_T)
        g.seg(4.8, X_T, 4.8, 12.1)
        g.arc(3.0, 12.0, 1.8, 2.1, 15, 155)

    elif ch == "k":
        g.seg(1.6, CAP_T, 1.6, BASE)
        g.seg(6.35, X_T, 1.75, 8.8)
        g.seg(3.2, 7.55, 6.5, BASE)

    elif ch == "l":
        g.seg(2.2, CAP_T, 4.0, CAP_T)
        g.seg(4.0, CAP_T, 4.0, BASE - 0.8)
        g.arc(5.1, BASE - 0.8, 1.1, 0.8, 70, 180)
        g.seg(5.1, BASE, 6.3, BASE)

    elif ch == "m":
        g.seg(1.05, X_T, 1.05, BASE, 0.48)
        g.arc(2.5, 6.5, 1.45, 1.9, 180, 360, 0.48)
        g.seg(3.95, 6.5, 3.95, BASE, 0.48)
        g.arc(5.45, 6.5, 1.5, 1.9, 180, 360, 0.48)
        g.seg(6.95, 6.5, 6.95, BASE, 0.48)

    elif ch == "n":
        g.seg(1.6, X_T, 1.6, BASE)
        g.arc(4.0, 7.0, 2.4, 2.4, 185, 360, power=2.4)
        g.seg(6.4, 7.0, 6.4, BASE)

    elif ch == "o":
        g.ring(C, MID_X, 2.55, 3.55, power=2.7)

    elif ch == "p":
        g.seg(1.6, X_T, 1.6, DESC)
        g.ring(4.1, MID_X, 2.45, 3.55, power=2.6)

    elif ch == "q":
        g.seg(6.4, X_T, 6.4, DESC)
        g.ring(3.9, MID_X, 2.45, 3.55, power=2.6)

    elif ch == "r":
        g.seg(2.0, X_T, 2.0, BASE)
        g.arc(4.3, 7.0, 2.3, 2.4, 185, 330, power=2.4)

    elif ch == "s":
        g.arc(C, 6.3, 2.25, 1.7, 170, 345)
        g.arc(C, 9.95, 2.3, 1.75, -10, 170)
        g.seg(1.85, 7.1, 6.15, 9.0)

    elif ch == "t":
        g.seg(3.5, 2.8, 3.5, BASE - 0.8)
        g.arc(4.7, BASE - 0.8, 1.2, 0.8, 55, 180)
        g.seg(1.6, 4.8, 6.0, 4.8)

    elif ch == "u":
        g.seg(1.6, X_T, 1.6, 9.2)
        g.seg(6.4, X_T, 6.4, BASE)
        g.arc(4.0, 9.2, 2.4, 2.5, 0, 180, power=2.4)

    elif ch == "v":
        g.seg(1.3, X_T, C, BASE)
        g.seg(6.7, X_T, C, BASE)

    elif ch == "w":
        g.seg(1.0, X_T, 2.35, BASE, 0.48)
        g.seg(2.35, BASE, C, 6.3, 0.46)
        g.seg(C, 6.3, 5.65, BASE, 0.46)
        g.seg(7.0, X_T, 5.65, BASE, 0.48)

    elif ch == "x":
        g.seg(1.4, X_T, 6.6, BASE)
        g.seg(6.6, X_T, 1.4, BASE)

    elif ch == "y":
        g.seg(1.4, X_T, 4.0, BASE - 0.4)
        g.seg(6.6, X_T, 3.0, DESC)
        g.arc(2.0, DESC - 0.7, 1.1, 0.7, 30, 145)

    elif ch == "z":
        g.seg(1.4, X_T, 6.6, X_T)
        g.seg(6.6, X_T, 1.4, BASE)
        g.seg(1.4, BASE, 6.6, BASE)

    # -------------------- Custom UI Glyphs 127..136 --------------------
    elif gid == 127:  # Hamburger menu
        for yy in (4.3, 7.8, 11.3):
            g.seg(1.2, yy, 6.8, yy)
    elif gid == 128:  # pi
        g.seg(1.2, X_T, 6.8, X_T)
        g.seg(2.7, X_T, 2.5, BASE)
        g.seg(5.3, X_T, 5.3, BASE)
    elif gid == 129:  # sqrt
        g.seg(1.0, 8.2, 2.4, BASE)
        g.seg(2.4, BASE, 4.4, CAP_T)
        g.seg(4.4, CAP_T, 7.0, CAP_T)
    elif gid == 130:  # backspace glyph
        g.seg(2.6, 5.0, 6.8, 5.0)
        g.seg(6.8, 5.0, 6.8, 10.6)
        g.seg(2.6, 10.6, 6.8, 10.6)
        g.seg(1.0, 7.8, 2.6, 5.0)
        g.seg(1.0, 7.8, 2.6, 10.6)
    elif gid == 131:  # divide
        g.seg(1.2, 7.8, 6.8, 7.8)
        g.dot(C, 4.8, 0.65)
        g.dot(C, 10.8, 0.65)
    elif gid == 132:  # multiply
        g.seg(1.8, 5.6, 6.2, 10.0)
        g.seg(6.2, 5.6, 1.8, 10.0)
    elif gid == 133:  # plus-minus
        g.seg(1.5, 6.0, 6.5, 6.0)
        g.seg(C, 3.6, C, 8.4)
        g.seg(1.5, 10.8, 6.5, 10.8)
    elif gid == 134:  # filled dot
        g.dot(C, 7.8, 2.2)
    elif gid == 135:  # hollow ring
        g.ring(C, 7.8, 2.3, 2.3, 0.5, 2.0)
    elif gid == 136:  # clock
        g.ring(C, 7.8, 2.9, 2.9, 0.45, 2.0)
        g.seg(C, 5.8, C, 7.8, 0.42)
        g.seg(C, 7.8, 5.5, 8.8, 0.42)

    return g


def rasterize_glyph(gid, scale):
    dim = 16 * scale
    # Slightly crisper stroke at 1x so stems read sharply at 8x16
    half_stroke = 0.50 if scale == 1 else 0.48
    builder = build_glyph(gid, half_stroke)
    out = bytearray(dim * dim)
    if not builder.ops:
        return out

    # Supersampling grid per pixel
    ss = 6 if scale == 1 else (4 if scale == 2 else 3)
    inv_ss = 1.0 / ss
    inv_n2 = 1.0 / (ss * ss)
    # Soft edge band width in design units
    aa_px = 0.60 / scale

    for py in range(dim):
        for px in range(dim):
            acc = 0.0
            for sy in range(ss):
                dy = (py + (sy + 0.5) * inv_ss) / scale
                for sx in range(ss):
                    dx = (px + (sx + 0.5) * inv_ss) / scale
                    d = builder.eval(dx, dy)
                    if d <= -aa_px:
                        acc += 1.0
                    elif d < aa_px:
                        # Linear coverage ramp across 1px
                        acc += 0.5 - 0.5 * (d / aa_px)
            cov = acc * inv_n2
            if cov > 0.01:
                # Slight gamma lift for bright-on-dark readability (Adwaita Dark)
                val = int(round(255.0 * (cov ** 0.85)))
                out[py * dim + px] = max(0, min(255, val))
    return out


def main():
    out_path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
        "assets",
        "font_mono.bin",
    )

    atlas = bytearray()
    # 384-byte advance width tables (3 scales x 128 entries)
    for scale in (1, 2, 3):
        row = bytearray(128)
        for i in range(NUM_GLYPHS):
            row[i] = ADV_BASE * scale
        atlas.extend(row)

    # Bitmaps per scale
    for scale in (1, 2, 3):
        print(f"Rasterizing scale {scale} ({16*scale}x{16*scale}, adv={ADV_BASE*scale}px)...")
        for gid in range(32, 32 + NUM_GLYPHS):
            atlas.extend(rasterize_glyph(gid, scale))

    expected_len = 384 + NUM_GLYPHS * (256 + 1024 + 2304)
    assert len(atlas) == expected_len, f"Size mismatch: {len(atlas)} != {expected_len}"
    with open(out_path, "wb") as f:
        f.write(atlas)
    print(f"Wrote {out_path} ({len(atlas)} bytes)")


if __name__ == "__main__":
    main()
