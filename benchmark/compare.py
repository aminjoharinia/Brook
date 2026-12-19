#!/usr/bin/env python3
"""Draws the README's "Why Brook" comparison: results/compare-light.svg and
compare-dark.svg (the README picks one with <picture>). The speed row comes
from results/summary.json; the other rows are written here, checked against
the library versions listed in results/RESULTS.md. Every cell has words next
to its mark, so neither color nor shape is the only key.

    python3 benchmark/compare.py
"""
import csv
import json
import os
from html import escape

root = os.path.dirname(os.path.abspath(__file__))
results = os.path.join(root, "results")
libs = json.load(open(os.path.join(results, "summary.json")))["libraries"]

times = {l["key"]: {r["id"]: r["medianUs"] for r in l["results"] if r.get("ok")} for l in libs}
# The timed scenarios, as in chart.py (the summary also holds the memory run).
titled = {r["scenario"] for r in csv.DictReader(open(os.path.join(results, "report", "scenarios.csv")))}
scenarios = [s for s in times["brook"] if s in titled]
wins = {k: 0 for k in times}
for s in scenarios:
    wins[min(times, key=lambda k: times[k].get(s, 1e18))] += 1

COLUMNS = [("brook", "Brook"), ("riverpod", "Riverpod"), ("bloc", "BLoC"), ("signals", "Signals"), ("getx5", "GetX 5")]
YES, PART, NO = "yes", "part", "no"
ROWS = [
    ("Undo and redo", "step back through changes",
     [(YES, "many values, one history"), (NO, "not included"), (PART, "add-on: replay_bloc"), (PART, "one value at a time"), (NO, "not included")]),
    ("Correct derived values", "never a half-updated result",
     [(YES, "computed once"), (YES, "computed once"), (PART, "correct, computed twice"), (YES, "computed once"), (NO, "shows a wrong value first")]),
    ("Batched updates", "100 writes, one notification",
     [(YES, "1 notification"), (YES, "1 notification"), (YES, "1 notification"), (YES, "1 notification"), (NO, "100 notifications")]),
    ("Async data", "loading, error, reload",
     [(YES, "with cache and retry"), (YES, "with cache and retry"), (NO, "write it yourself"), (YES, "async signals"), (PART, "loading states only")]),
    ("Dependency injection", "share and swap objects",
     [(YES, "typed, per page"), (YES, "providers"), (YES, "BlocProvider"), (PART, "signals only"), (PART, "one global registry")]),
    ("Navigation", "routes and their arguments",
     [(YES, "typed arguments"), (NO, "use another package"), (NO, "use another package"), (NO, "use another package"), (PART, "untyped arguments")]),
    ("Translations", "change language live",
     [(YES, "with plural rules"), (NO, "use another package"), (NO, "use another package"), (NO, "use another package"), (YES, "simple plurals")]),
]

PAD, LABEL_W, COL_W = 32, 226, 188
HEAD_Y, HEAD_H, ROW_H = 100, 44, 62
W = PAD * 2 + LABEL_W + COL_W * len(COLUMNS)
H = HEAD_Y + HEAD_H + ROW_H * (len(ROWS) + 1) + 52

THEMES = {
    "light": dict(bg="#ffffff", t1="#191919", t2="#666666", line="#e6e6e6", accent="#1f6fc9", tint="#eef5fd", mute="#8a8a8a"),
    "dark": dict(bg="#191919", t1="#efefef", t2="#a3a3a3", line="#2e2e2e", accent="#5aa7f5", tint="#1d2a38", mute="#858585"),
}


def mark(kind, x, y, color, bg):
    """A 16 px mark centered on (x, y): check, half disc or dash."""
    if kind == YES:
        return (f'<circle cx="{x}" cy="{y}" r="8" fill="{color}"/><path d="M{x - 3.6},{y + 0.2} l2.6,2.7 l4.8,-5.4" '
                f'fill="none" stroke="{bg}" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/>')
    if kind == PART:
        return (f'<circle cx="{x}" cy="{y}" r="7.2" fill="none" stroke="{color}" stroke-width="1.6"/>'
                f'<path d="M{x},{y - 7.2} a7.2,7.2 0 0 0 0,14.4 z" fill="{color}"/>')
    return f'<path d="M{x - 5},{y} h10" stroke="{color}" stroke-width="2" stroke-linecap="round"/>'


def draw(c):
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" '
           'font-family="-apple-system, BlinkMacSystemFont, \'Segoe UI\', Helvetica, Arial, sans-serif">']

    def text(x, y, s, size, color, weight=400, anchor="start"):
        out.append(f'<text x="{x}" y="{y}" font-size="{size}" fill="{color}" font-weight="{weight}" '
                   f'text-anchor="{anchor}">{escape(s)}</text>')

    out.append(f'<rect width="{W}" height="{H}" rx="12" fill="{c["bg"]}"/>')
    text(PAD, 46, "What each library gives you", 24, c["t1"], 650)
    lx = PAD
    for kind, name, width in ((YES, "included", 92), (PART, "partly, or as an add-on", 184), (NO, "no", 40)):
        out.append(mark(kind, lx + 8, 74, c["accent"] if kind == YES else c["mute"], c["bg"]))
        text(lx + 23, 79, name, 14, c["t2"])
        lx += width
    x0 = PAD + LABEL_W
    body_h = HEAD_H + ROW_H * (len(ROWS) + 1)
    out.append(f'<rect x="{x0}" y="{HEAD_Y}" width="{COL_W}" height="{body_h}" rx="10" fill="{c["tint"]}"/>')
    for i, (key, name) in enumerate(COLUMNS):
        text(x0 + i * COL_W + COL_W / 2, HEAD_Y + 29, name, 16, c["accent"] if key == "brook" else c["t1"], 650, "middle")

    def row(r, title, sub):
        y = HEAD_Y + HEAD_H + r * ROW_H
        out.append(f'<path d="M{PAD},{y} H{W - PAD}" stroke="{c["line"]}"/>')
        text(PAD, y + 27, title, 15, c["t1"], 600)
        text(PAD, y + 46, sub, 12.5, c["t2"])
        return y

    for r, (title, sub, cells) in enumerate(ROWS):
        y = row(r, title, sub)
        for i, (kind, words) in enumerate(cells):
            cx = x0 + i * COL_W + COL_W / 2
            own = i == 0
            out.append(mark(kind, cx, y + 21, c["accent"] if kind == YES else c["mute"], c["tint"] if own else c["bg"]))
            text(cx, y + 47, words, 12.5, c["t1"] if own else c["t2"], 600 if own else 400, "middle")
    y = row(len(ROWS), "Fastest in the benchmark", f"of {len(scenarios)} scenarios")
    for i, (key, _) in enumerate(COLUMNS):
        own = key == "brook"
        text(x0 + i * COL_W + COL_W / 2, y + 40, str(wins[key]), 26 if own else 20,
             c["accent"] if own else c["t2"], 700 if own else 500, "middle")
    text(PAD, H - 20, "Riverpod 3.5 · BLoC 9.2 · Signals 7.1 · GetX 5 release candidate. "
         "Speed and correctness: benchmark/results/RESULTS.md.", 12, c["t2"])
    out.append("</svg>")
    return "\n".join(out) + "\n"


for theme, colors in THEMES.items():
    path = os.path.join(results, f"compare-{theme}.svg")
    with open(path, "w") as f:
        f.write(draw(colors))
    print(f"wrote {os.path.relpath(path, root)}")
