#!/usr/bin/env python3
"""Draws results/chart.svg from results/summary.json: one small panel per
scenario, one bar per library, each panel scaled to its own fastest result
(bars past CAP times the fastest are cut, with their value written out).
Brook is drawn in the accent color, the other libraries in gray; every bar is
named and labeled, so color is never the only key. Writes chart-light.svg and
chart-dark.svg (the README picks one with <picture>).

    python3 benchmark/chart.py
"""
import csv
import json
import os
import sys
from html import escape

root = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
results = os.path.join(root, "results")
summary = json.load(open(os.path.join(results, "summary.json")))
titles = {r["scenario"]: r["title"] for r in csv.DictReader(open(os.path.join(results, "report", "scenarios.csv")))}

SHORT = {"brook": "Brook", "getx5": "GetX 5", "riverpod": "Riverpod", "bloc": "BLoC", "signals": "Signals"}
CAP = 6.0  # bars longer than CAP x the fastest are cut

libs = summary["libraries"]
scenarios = [r["id"] for r in libs[0]["results"] if r["id"] in titles]
times = {lib["key"]: {r["id"]: r["medianUs"] for r in lib["results"] if r.get("ok")} for lib in libs}


def fmt(us):
    if us >= 1_000_000:
        return f"{us / 1_000_000:.2f} s"
    if us >= 1000:
        return f"{us / 1000:.2f} ms"
    return f"{us:.0f} µs"


COLS = 3
PANEL_W, LABEL_W, VALUE_W = 384, 68, 78
BAR_H, BAR_GAP = 14, 6
TITLE_H = 30
BAR_W = PANEL_W - LABEL_W - VALUE_W - 12
PANEL_H = TITLE_H + len(libs) * (BAR_H + BAR_GAP) + 18
PAD_X, HEAD_H, FOOT_H = 32, 112, 56
rows = (len(scenarios) + COLS - 1) // COLS
W = PAD_X * 2 + COLS * PANEL_W
H = HEAD_H + rows * PANEL_H + FOOT_H

fastest_count = sum(1 for s in scenarios if min(times, key=lambda k: times[k].get(s, 1e18)) == "brook")

THEMES = {
    "light": dict(bg="#ffffff", t1="#191919", t2="#666666", grid="#e6e6e6", base="#c4c4c4",
                  brook="#257de0", other="#c2c2c2"),
    "dark": dict(bg="#191919", t1="#efefef", t2="#9c9c9c", grid="#2e2e2e", base="#4a4a4a",
                 brook="#338ced", other="#5c5c5c"),
}


def draw(theme):
  c = THEMES[theme]
  STYLE = (f"<style>.bg{{fill:{c['bg']}}} .t1{{fill:{c['t1']}}} .t2{{fill:{c['t2']}}} "
           f".grid{{stroke:{c['grid']};stroke-width:1}} .base{{stroke:{c['base']};stroke-width:1}} "
           f".brook{{fill:{c['brook']}}} .other{{fill:{c['other']}}} .cut{{fill:{c['bg']}}}</style>")
  out = []
  add = out.append
  add(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" '
      'font-family="-apple-system, BlinkMacSystemFont, \'Segoe UI\', Helvetica, Arial, sans-serif">')
  add(STYLE)
  add(f'<rect class="bg" width="{W}" height="{H}" rx="12"/>')
  add(f'<text class="t1" x="{PAD_X}" y="46" font-size="24" font-weight="650">'
      f'Brook is the fastest in {fastest_count} of {len(scenarios)} scenarios</text>')
  add(f'<text class="t2" x="{PAD_X}" y="74" font-size="14">Median time per run, release (AOT) macOS builds, best of '
      f'{libs[0]["runs"]} runs. Shorter is faster; each panel is scaled to its fastest library.</text>')
  add(f'<text class="t2" x="{PAD_X}" y="94" font-size="14">{escape(summary["machine"]["cpu"])}. '
      'Bars past 6× the fastest are cut, with the value inside.</text>')

  for i, s in enumerate(scenarios):
      px = PAD_X + (i % COLS) * PANEL_W
      py = HEAD_H + (i // COLS) * PANEL_H
      best = min(times[k][s] for k in times if s in times[k])
      add(f'<text class="t1" x="{px}" y="{py + 18}" font-size="14" font-weight="600">{escape(titles[s])}</text>')
      x0 = px + LABEL_W
      # A recessive guide where bars are cut.
      for mult in (CAP,):
          gx = x0 + BAR_W * mult / CAP
          add(f'<line class="grid" x1="{gx:.1f}" y1="{py + TITLE_H - 4}" x2="{gx:.1f}" '
              f'y2="{py + TITLE_H + len(libs) * (BAR_H + BAR_GAP) - BAR_GAP + 4}"/>')
      add(f'<line class="base" x1="{x0}" y1="{py + TITLE_H - 4}" x2="{x0}" '
          f'y2="{py + TITLE_H + len(libs) * (BAR_H + BAR_GAP) - BAR_GAP + 4}"/>')
      for j, lib in enumerate(libs):
          key = lib["key"]
          y = py + TITLE_H + j * (BAR_H + BAR_GAP)
          cls = "brook" if key == "brook" else "other"
          weight = ' font-weight="650"' if key == "brook" else ""
          add(f'<text class="{"t1" if key == "brook" else "t2"}" x="{x0 - 8}" y="{y + BAR_H - 3}" '
              f'font-size="12" text-anchor="end"{weight}>{SHORT[key]}</text>')
          us = times[key].get(s)
          if us is None:
              add(f'<text class="t2" x="{x0 + 6}" y="{y + BAR_H - 3}" font-size="12">failed</text>')
              continue
          ratio = us / best
          w = max(3.0, BAR_W * min(ratio, CAP) / CAP)
          # Square at the baseline, 4px rounded at the data end.
          r = min(4.0, w / 2, BAR_H / 2)
          add(f'<path class="{cls}" d="M{x0},{y} h{w - r:.1f} a{r},{r} 0 0 1 {r},{r} v{BAR_H - 2 * r} '
              f'a{r},{r} 0 0 1 -{r},{r} h-{w - r:.1f} z"/>')
          if ratio > CAP:
              cx = x0 + w - 16
              add(f'<path class="cut" d="M{cx:.1f},{y + BAR_H + 1} l5,-{BAR_H + 2} h3 l-5,{BAR_H + 2} z"/>')
          label = fmt(us) if ratio <= 1.0005 else f"{fmt(us)} · {ratio:.1f}×"
          if ratio > CAP:
              # A cut bar has no room after it: the label goes inside, before the cut.
              add(f'<text class="t1" x="{x0 + w - 24:.1f}" y="{y + BAR_H - 3}" font-size="11.5" '
                  f'text-anchor="end">{label}</text>')
          else:
              add(f'<text class="{"t1" if key == "brook" else "t2"}" x="{x0 + w + 6:.1f}" y="{y + BAR_H - 3}" '
                  f'font-size="11.5"{weight}>{label}</text>')

  versions = " · ".join(
      f'{SHORT[l["key"]]} {next(iter(l["versions"].values()), "2.2.0").replace("-release-candidate-", "-rc")}'
      for l in libs
  )
  add(f'<text class="t2" x="{PAD_X}" y="{H - 24}" font-size="12">{escape(versions)}. '
      'Scenarios and method: benchmark/README.md.</text>')
  add("</svg>")
  return "\n".join(out) + "\n"


for theme in THEMES:
    path = os.path.join(results, f"chart-{theme}.svg")
    open(path, "w").write(draw(theme))
    print(f"wrote {os.path.relpath(path, root)}")
