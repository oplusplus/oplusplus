#!/usr/bin/env python3
"""Draws assets/speed-*.svg from the table of speeds in README.md."""
import math, pathlib, re
root = pathlib.Path(__file__).parent.parent
rows = re.findall(r"^\| ([\w-]+) \| ([\w+]+) \| ([\d.]+)× \| ([\d.]+)× \| (?:[\d.]+×|–) \| [\d.]+× \| [\d.]+× \| (?:[\d.]+×|–) \|$", (root / "README.md").read_text(), re.M)
assert len(rows) == 61, len(rows)

def chart(name, column, other, ticks, left):
    lo, hi = math.log(ticks[0]), math.log(ticks[-1])
    x = lambda v: round(left + (635 - left) * (math.log(v) - lo) / (hi - lo), 1)
    one, y, parts = x(1), 90, []
    # Both sets have a few names in common.
    names = [r[0] for r in rows]
    all_ = sorted(((float(r[column]), r[0] if names.count(r[0]) == 1 else f"{r[0]} ({r[1]})", r[column]) for r in rows), reverse=True)
    for v, n, s in all_:
        # A bar goes from 1× to its value and is round at that end.
        w, d = max(abs(x(v) - one), 2), 1 if v >= 1 else -1
        r = min(4, w)
        parts.append(f'<path d="M{one} {y}h{d * (w - r):.1f}a{r} {r} 0 0 {int(d > 0)} {d * r} {r}v{16 - 2 * r}'
                     f'a{r} {r} 0 0 {int(d > 0)} {-d * r} {r}H{one}Z" fill="{"#dc1f3a" if d > 0 else "#8a8380"}"/>'
                     f'<text x="{left - 10}" y="{y + 12}" text-anchor="end">{n}</text><text x="{max(x(v), one) + 10:.1f}" y="{y + 12}">{s}×</text>')
        y += 22
    end = y - 2
    best, worst = max(all_), min(all_)
    label = f"O++ speed compared with {other} on {len(rows)} benchmarks, from {best[2]}× for {best[1]} to {worst[2]}× for {worst[1]}"
    out = f"""<svg xmlns="http://www.w3.org/2000/svg" width="720" height="{end + 44}" viewBox="0 0 720 {end + 44}" role="img" aria-labelledby="title">
  <title id="title">{label}</title>
  <rect x="1" y="1" width="718" height="{end + 42}" rx="18" fill="#0e0e0e" stroke="#3a3a3a" stroke-width="2"/>
  <g font-family="system-ui, -apple-system, 'Segoe UI', 'Noto Sans', sans-serif" fill="#fff4ed" font-size="14">
    <text x="24" y="38" font-size="20" font-weight="700">O++ speed compared with {other}</text>
    <text x="24" y="60" fill="#b8b0ac">CPU cycles, {len(rows)} benchmarks from LuaJIT and Luau. Logarithmic scale. Grey: O++ is slower.</text>
    <path d="{"".join(f"M{x(t)} 84V{end}" for t in ticks)}" stroke="#2b2b2b"/>
    {"".join(parts)}
    <path d="M{one} 84V{end}" stroke="#b8b0ac" stroke-width="1.5" stroke-dasharray="6 4"/>
    <g font-size="13" text-anchor="middle" fill="#b8b0ac">{"".join(f'<text x="{x(t)}" y="{end + 20}">{t:g}×</text>' for t in ticks)}</g>
  </g>
</svg>
"""
    (root / f"assets/{name}.svg").write_text(out)

chart("speed-dark", 2, "PUC Lua", [.5, 1, 2, 5, 10, 20, 50], 185)
chart("speed-luajit-dark", 3, "LuaJIT", [.25, .5, 1, 2, 4], 185)
