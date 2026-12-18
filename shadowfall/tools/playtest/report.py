"""Builds the playtest report (one HTML page, figures and tables) from the playtester's JSON.

    python shadowfall/tools/playtest/report.py [--run docs/teen/playtest/run] [--out docs/teen/playtest/report.html]

Reads run_kid.json and run_pro.json (either may be missing), copies the thumbnails the page uses
next to it (thumbs/), and writes the page. No packages needed: the charts are inline SVG.
The fix list = rules over the numbers (below) + findings.json (things the run showed that numbers
don't: story cards never shown, a castle you can't walk into...).
"""
import argparse
import html
import json
import os
import shutil
import statistics

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
KID, PRO = "#d9822b", "#4a7fb5"
GREY, RED, GREEN = "#9a9a9a", "#c0392b", "#2e8b57"
# 7-8 year olds: thresholds the rules use
KID_HITS_HARD = 6           # hits in one cave
REWARD_GAP_LONG = 45.0      # s with nothing to pick up
TOO_DARK = 0.45             # share of near-black pixels
DIM = 0.12                  # mean brightness
SAME_PRINT = 40             # sum of 8 x 8 grey differences (0..15 each) below this: looks the same


def load(run_dir, skill):
    p = os.path.join(run_dir, f"run_{skill}.json")
    if not os.path.exists(p):
        return None
    with open(p) as f:
        return json.load(f)


def esc(s):
    return html.escape(str(s))


def short(name, n=16):
    return name if len(name) <= n else name[: n - 1] + "…"


# ------------------------------------------------------------------ numbers per area

def area_rows(kid, pro):
    """One row per area in the kid's play order (pro's areas matched by file)."""
    base = kid or pro
    pro_by = {a["file"]: a for a in (pro or {}).get("areas", [])}
    kid_by = {a["file"]: a for a in (kid or {}).get("areas", [])}
    rows = []
    for a in base["areas"]:
        k, p = kid_by.get(a["file"]), pro_by.get(a["file"])
        rows.append({"file": a["file"], "name": a["name"], "land": a["land"], "kind": a["kind"],
                     "order": a["order"], "kid": k, "pro": p})
    return rows


def reward_gaps(a):
    """Seconds between rewards (from entry, and to the end)."""
    if not a:
        return []
    ts = [0.0] + [r["t"] for r in a["rewards"] if r["kind"] != "lost gold"] + [a.get("seconds", 0.0)]
    return [round(b - x, 1) for x, b in zip(ts, ts[1:]) if b >= x]


def hardness(a):
    return 0 if not a else len(a["hits"]) + 3 * len(a["knockouts"]) + (8 if too_hard(a) else 0)


def status(a):
    """done | too hard (knockouts ran out: difficulty) | robot can't (no route: rope, dash, wall climb;
    not difficulty) | timed out."""
    if not a:
        return "-"
    if "outcome" in a:
        return a["outcome"]
    if a["completed"]:
        return "done"
    return "too hard" if str(a.get("why", "")).endswith("knockouts") else "robot can't"


def too_hard(a):
    return status(a) == "too hard"


def robot_cant(a):
    return status(a) in ("robot can't", "timed out")


def causes(a):
    out = {}
    for h in (a or {}).get("hits", []):
        c = h["cause"].split(":")[0] if h["cause"].startswith("other") else h["cause"].replace("monster:", "")
        out[c] = out.get(c, 0) + 1
    return out


# ------------------------------------------------------------------ SVG charts

def bars(rows, series, title, h=170, ymax=None, marks=None):
    """Grouped bars: series = [(label, colour, fn(row) -> number)]. marks(row) -> text over the group."""
    w, left, bottom, top = 1000, 34, 58, 22
    n = max(1, len(rows))
    gw = (w - left - 6) / n
    vals = [[fn(r) or 0 for (_, _, fn) in series] for r in rows]
    ymax = ymax or max([max(v) for v in vals] + [1])
    sy = (h - bottom - top) / ymax
    s = [f'<svg viewBox="0 0 {w} {h}" class="chart"><text x="{left}" y="14" class="t">{esc(title)}</text>']
    for k in range(0, int(ymax) + 1, max(1, int(ymax // 4) or 1)):
        y = h - bottom - k * sy
        s.append(f'<line x1="{left}" x2="{w}" y1="{y:.1f}" y2="{y:.1f}" class="g"/><text x="{left - 4}" y="{y + 3:.1f}" class="ax" text-anchor="end">{k}</text>')
    bw = gw * 0.8 / len(series)
    for i, (r, v) in enumerate(zip(rows, vals)):
        x0 = left + i * gw + gw * 0.1
        for j, ((label, col, _), val) in enumerate(zip(series, v)):
            bh = min(val, ymax) * sy
            s.append(f'<rect x="{x0 + j * bw:.1f}" y="{h - bottom - bh:.1f}" width="{bw - 1:.1f}" height="{bh:.1f}" fill="{col}"><title>{esc(r["name"])}: {label} {val}</title></rect>')
        if marks:
            m = marks(r)
            if m:
                s.append(f'<text x="{x0 + gw * 0.4:.1f}" y="{h - bottom - 3 - max(min(max(v), ymax) * sy, 0):.1f}" class="mk" text-anchor="middle">{m}</text>')
        s.append(f'<text transform="translate({x0 + gw * 0.45:.1f},{h - bottom + 6}) rotate(55)" class="ax">{esc(short(r["name"]))}</text>')
    lx = w - 10
    for label, col, _ in reversed(series):
        lx -= 8 * len(label) + 22
        s.append(f'<rect x="{lx}" y="5" width="10" height="10" fill="{col}"/><text x="{lx + 14}" y="14" class="ax">{esc(label)}</text>')
    s.append("</svg>")
    return "".join(s)


def dots(shots, title, h=150):
    """Each screenshot in play order: brightness (dot) and near-black share (bar)."""
    w, left, bottom, top = 1000, 34, 20, 22
    n = max(1, len(shots))
    gw = (w - left - 6) / n
    sy = h - bottom - top
    s = [f'<svg viewBox="0 0 {w} {h}" class="chart"><text x="{left}" y="14" class="t">{esc(title)}</text>']
    for v in (0.25, 0.5, 0.75, 1.0):
        y = h - bottom - v * sy
        s.append(f'<line x1="{left}" x2="{w}" y1="{y:.1f}" y2="{y:.1f}" class="g"/><text x="{left - 4}" y="{y + 3:.1f}" class="ax" text-anchor="end">{v}</text>')
    y = h - bottom - TOO_DARK * sy
    s.append(f'<line x1="{left}" x2="{w}" y1="{y:.1f}" y2="{y:.1f}" stroke="{RED}" stroke-dasharray="4 3"/>')
    for i, sh in enumerate(shots):
        x = left + i * gw + gw / 2
        bh = sh["near_black"] * sy
        s.append(f'<rect x="{x - gw * 0.35:.1f}" y="{h - bottom - bh:.1f}" width="{gw * 0.7:.1f}" height="{bh:.1f}" fill="#444" opacity=".55"><title>{esc(sh["area"])} {esc(sh["what"])}: near-black {sh["near_black"]}</title></rect>')
        s.append(f'<circle cx="{x:.1f}" cy="{h - bottom - sh["brightness"] * sy:.1f}" r="3" fill="#f0c040" stroke="#333" stroke-width=".5"><title>brightness {sh["brightness"]}</title></circle>')
        s.append(f'<circle cx="{x:.1f}" cy="{h - bottom - min(1, sh["colourful"] * 2) * sy:.1f}" r="2.4" fill="{GREEN}"><title>colourful {sh["colourful"]}</title></circle>')
    s.append(f'<text x="{w - 380}" y="14" class="ax">grey bar = share near black (red line {TOO_DARK}) · yellow = brightness · green = colour ×2</text></svg>')
    return "".join(s)


def timeline(story, total, title, h=90):
    w, left = 1000, 34
    total = max(total, 1.0)
    s = [f'<svg viewBox="0 0 {w} {h}" class="chart"><text x="{left}" y="14" class="t">{esc(title)}</text>',
         f'<line x1="{left}" x2="{w - 6}" y1="{h - 30}" y2="{h - 30}" stroke="#888"/>']
    for b in story:
        x = left + (w - left - 6) * min(1.0, b["t"] / total)
        col = GREY if not b.get("shown", True) else (PRO if b["who"] != "caption" else KID)
        s.append(f'<line x1="{x:.1f}" x2="{x:.1f}" y1="{h - 52}" y2="{h - 30}" stroke="{col}" stroke-width="2"><title>{esc(b["where"])} · {esc(b["who"])}: {esc(b["text"][:120])}</title></line>')
    for m in range(0, int(total / 60) + 1, max(1, int(total / 60 / 10) or 1)):
        x = left + (w - left - 6) * m * 60 / total
        s.append(f'<text x="{x:.1f}" y="{h - 16}" class="ax" text-anchor="middle">{m}m</text>')
    s.append(f'<text x="{w - 380}" y="{h - 2}" class="ax">blue = a person talks · orange = caption · grey = story card in data, never shown</text></svg>')
    return "".join(s)


# ------------------------------------------------------------------ the fix list

CHANGE_FOR = {   # what to change for the cause that hurts a kid most
    "Zombie": "Zombies: a longer arms-up tell before the lunge (30 -> 45 f), a shorter lunge, at most 1 on screen in the first lands",
    "arrow": "Skeletons: a longer bow glow (1.2 -> 2 s), slower arrows, and they keep their distance less far so a kid can reach them",
    "spikes": "Spikes: fewer in a row over pits, a gap of 2 safe squares between spike runs, and the safe spot after a hit on the near side",
    "spike trap": "Spike traps: a visible warning before they pop (like the jets' fizzle) and a longer quiet time (TRAP_DOWN 78 -> 110 f)",
    "lava": "Lava: a 1-square stone rim round pools, and a glow on the edge; rising lava slower for kids (LAVA_RISE 1 -> 0.6 tiles/s)",
    "rising lava": "Rising lava: wait longer (LAVA_WAIT 2 -> 4 s) and rise slower",
}


def auto_fixes(rows, kid, pro):
    fixes = []
    played = [r for r in rows if r["kid"] and not robot_cant(r["kid"])]
    stuck = [r for r in played if too_hard(r["kid"]) and r["pro"] and r["pro"]["completed"] and r["kind"] != "throne"]
    if stuck:
        fixes.append({"area": "difficulty", "score": 10, "where": stuck[0]["name"],
                      "problem": f"A kid gives up in {len(stuck)} place(s) the pro clears",
                      "evidence": "; ".join(f'{r["name"]}: kid {len(r["kid"]["hits"])}h/{len(r["kid"]["knockouts"])}ko in {r["kid"]["seconds"]:.0f}s, pro {len(r["pro"]["hits"])}h in {r["pro"]["seconds"]:.0f}s' for r in stuck[:4]),
                      "change": "A lantern shrine (C) and a healing spring (u) half way; take out the worst hazard in each (see the hardest-spots table)", "effort": "S"})
    both = [r for r in played if too_hard(r["kid"]) and r["pro"] and too_hard(r["pro"])]
    if both:
        fixes.append({"area": "difficulty", "score": 9, "where": both[0]["name"],
                      "problem": f"{len(both)} place(s) even the frame-perfect robot can't survive",
                      "evidence": "; ".join(f'{r["name"]}: pro {len(r["pro"]["hits"])}h/{len(r["pro"]["knockouts"])}ko, top cause {max(causes(r["pro"]).items(), key=lambda x: x[1])[0]}' for r in both[:4]),
                      "change": "Rebalance these first: fewer monsters per screen, slower rising lava, a shrine before each lava run", "effort": "M"})
    throne = next((r for r in rows if r["kind"] == "throne"), None)
    if throne and throne["kid"] and not throne["kid"]["completed"]:
        k = throne["kid"]
        phases = sorted({h["cause"] for h in k["hits"]})
        fixes.append({"area": "difficulty", "score": 9, "where": throne["name"],
                      "problem": "A kid can't get past the Shadow King's first phase",
                      "evidence": f'kid lost {len(k["knockouts"])} times, {len(k["hits"])} hits in {k["seconds"]:.0f}s (about {len(k["hits"]) / max(1, len(k["knockouts"])):.0f} a life), all in {", ".join(phases)}; pro won in {throne["pro"]["seconds"] if throne["pro"] else 0:.0f}s',
                      "change": "A slower slash wind-up in phase 1, a heart drop after each phase, and a checkpoint at each new phase", "effort": "S"})
    cause_tot = {}
    for r in played:
        for c, n in causes(r["kid"]).items():
            if not c.startswith("the Shadow King"):
                cause_tot[c] = cause_tot.get(c, 0) + n
    top = sorted(cause_tot.items(), key=lambda x: -x[1])[:4]
    for i, (c, n) in enumerate(top[:2]):
        worst = max(played, key=lambda r: causes(r["kid"]).get(c, 0))
        fixes.append({"area": "difficulty", "score": 8 - i, "where": worst["name"],
                      "problem": f"{c} cause {n} of the kid's cave hits" + (" (the most)" if i == 0 else ""),
                      "evidence": f'all kid hits: {", ".join(f"{a} {m}" for a, m in top)}; most in {worst["name"]} ({causes(worst["kid"]).get(c, 0)})',
                      "change": CHANGE_FOR.get(c, f"Make {c} easier to see coming and to time"), "effort": "S"})
    gaps = [(max(reward_gaps(r["kid"]) or [0]), r) for r in played if r["kind"] != "throne"]
    long = sorted([(g, r) for g, r in gaps if g > REWARD_GAP_LONG], key=lambda x: -x[0])
    if long:
        fixes.append({"area": "rewards", "score": 7, "where": long[0][1]["name"],
                      "problem": f"{len(long)} place(s) go >{int(REWARD_GAP_LONG)} s with nothing to pick up",
                      "evidence": ", ".join(f'{r["name"]} {g:.0f}s' for g, r in long[:5]) + "; castle levels: 0 rewards for a kid",
                      "change": "A gem ($) trail every 10-15 s of the route, a chest (T) before the hard part, gems in the castle", "effort": "S"})
    lost = [(r, sum(1 for w in r["kid"]["rewards"] if w["kind"] == "lost gold")) for r in played]
    lost = [(r, n) for r, n in lost if n]
    if lost:
        fixes.append({"area": "rewards", "score": 8, "where": lost[0][0]["name"],
                      "problem": "Every knockout takes all the kid's gold (the Lost Light)",
                      "evidence": f'gold lost {sum(n for _, n in lost)} times in {len(lost)} places (' + ", ".join(r["name"] for r, _ in lost[:4]) + ")",
                      "change": "Turn on assist_keep_gold by default for kids (the flag exists), or lose only half", "effort": "S"})
    shots = (kid or pro or {}).get("shots", [])
    dark = sorted([s for s in shots if s["near_black"] > TOO_DARK or s["brightness"] < DIM], key=lambda s: -s["near_black"])
    if dark:
        fixes.append({"area": "visuals", "score": 8, "where": dark[0]["area"], "shot": dark[0]["name"],
                      "problem": f"{len(dark)} of {len(shots)} screens are mostly near-black (mean brightness {statistics.mean(s['brightness'] for s in shots):.2f})",
                      "evidence": ", ".join(f'{s["area"]} {s["near_black"]:.0%}' for s in dark[:6]),
                      "change": "For 7-8: cap the gloom at stage 1, a bigger lantern pool, brighter dark-cave backdrops and title", "effort": "M"})
    same = repeated(shots)
    if same:
        fixes.append({"area": "visuals", "score": 4, "where": same[0][0]["area"],
                      "problem": f"{len(same)} screen pair(s) look nearly the same (mostly the dark entries)",
                      "evidence": "; ".join(f"{a['area']} ≈ {b['area']}" for a, b in same[:3]),
                      "change": "A painted backdrop (levels/polish/) for each cave so each reads as a new place", "effort": "L"})
    return fixes


def repeated(shots):
    out = []
    for i, a in enumerate(shots):
        for b in shots[i + 1:]:
            if a["area"] != b["area"] and a.get("print") and b.get("print"):
                if sum(abs(x - y) for x, y in zip(a["print"], b["print"])) < SAME_PRINT:
                    out.append((a, b))
    return out


# ------------------------------------------------------------------ the page

CSS = """
body{font:12px/1.35 -apple-system,Helvetica,Arial,sans-serif;margin:14px;color:#222;max-width:1040px}
h1{font-size:18px;margin:0 0 4px} h2{font-size:14px;margin:14px 0 4px;border-bottom:1px solid #ddd}
table{border-collapse:collapse;width:100%;font-size:11px} td,th{border-bottom:1px solid #eee;padding:2px 4px;text-align:left;vertical-align:top}
th{background:#f4f4f4} .chart{width:100%;height:auto} .t{font-weight:600;font-size:12px} .ax{font-size:9px;fill:#555}
.g{stroke:#eee} .mk{font-size:10px;fill:#c0392b;font-weight:700} .tiles{display:flex;gap:8px;flex-wrap:wrap}
.tile{border:1px solid #ddd;border-radius:6px;padding:4px 8px;min-width:110px} .tile b{font-size:16px;display:block}
.k{color:#d9822b} .p{color:#4a7fb5} img{display:block} .S{color:#2e8b57}.M{color:#d9822b}.L{color:#c0392b}
.small{font-size:10px;color:#666} @media print{h2{page-break-after:avoid}}
"""


def tiles(kid, pro, rows):
    def stat(run):
        if not run:
            return "-", "-", "-", "-"
        a = run["areas"]
        return (f'{sum(x["completed"] for x in a)}/{len(a)}', sum(len(x["hits"]) for x in a),
                sum(len(x["knockouts"]) for x in a), f'{sum(x["seconds"] for x in a) / 60:.0f} min')
    k, p = stat(kid), stat(pro)
    walked = [l for l in (kid or pro)["legs"] if l["walked"]]
    legs = (kid or pro)["legs"]
    story = (kid or pro)["story"]
    shown = sum(1 for s in story if s.get("shown", True))
    out = ['<div class="tiles">']
    for label, i in (("places beaten", 0), ("hits", 1), ("knockouts", 2), ("play time", 3)):
        out.append(f'<div class="tile">{label}<b><span class="k">{k[i]}</span> · <span class="p">{p[i]}</span></b><span class="small">kid · pro</span></div>')
    out.append(f'<div class="tile">map legs walked<b>{len(walked)}/{len(legs)}</b><span class="small">rest jumped</span></div>')
    out.append(f'<div class="tile">story lines shown<b>{shown}</b><span class="small">{len(story) - shown} in data, never shown</span></div>')
    out.append("</div>")
    return "".join(out)


def thumb(name, run_dir, out_dir, used):
    if not name:
        return ""
    src = os.path.join(run_dir, "shots", name + "_t.jpg")
    if not os.path.exists(src):
        return ""
    used.add(name)
    return f'<img src="thumbs/{esc(name)}_t.jpg" width="88" height="50" alt="">'


def summary(run):
    """The headline numbers of one run, for before -> after."""
    if not run:
        return {}
    a = [x for x in run["areas"]]
    shots = run.get("shots", [])
    gaps = [max(reward_gaps(x) or [0]) for x in a if x["kind"] != "throne" and not robot_cant(x)]
    return {"places cleared": sum(x["completed"] for x in a),
            "knockouts": sum(len(x["knockouts"]) for x in a),
            "hits": sum(len(x["hits"]) for x in a),
            "hits by monsters": sum(1 for x in a for h in x["hits"] if h["cause"].startswith("monster:")),
            "gave up (too hard)": sum(too_hard(x) for x in a),
            "near-black screens": f'{sum(s["near_black"] > TOO_DARK for s in shots)}/{len(shots)}',
            "gold lost (times)": sum(1 for x in a for w in x["rewards"] if w["kind"] == "lost gold"),
            "longest gap without a pickup (s)": round(max(gaps or [0])),
            "Shadow King": next((status(x) for x in a if x["kind"] == "throne"), "-")}


def before_after(before_dir, kid, pro, label="Before → after the fixes"):
    sums = {sk: (summary(load(before_dir, sk)), summary(now)) for sk, now in (("kid", kid), ("pro", pro))}
    keys = list(sums["kid"][1] or sums["pro"][1])
    rows = "".join(f'<tr><td>{esc(k)}</td>' + "".join(f'<td>{esc(sums[sk][0].get(k, "-"))} → <b>{esc(sums[sk][1].get(k, "-"))}</b></td>' for sk in ("kid", "pro")) + "</tr>" for k in keys)
    return (f"<h2>0 · {esc(label)} (same seed)</h2>"
            "<table><tr><th>measure</th><th>kid</th><th>pro</th></tr>" + rows + "</table>")


def build(run_dir, out_path, findings_path, before_dir=None, label="Before → after the fixes", extra=None):
    kid, pro = load(run_dir, "kid"), load(run_dir, "pro")
    if not kid and not pro:
        raise SystemExit(f"no run_kid.json or run_pro.json in {run_dir}")
    rows = area_rows(kid, pro)
    out_dir = os.path.dirname(os.path.abspath(out_path))
    used = set()
    base = kid or pro
    model = base["model"]
    p = [f"<!doctype html><html><head><meta charset='utf-8'><title>Shadowfall playtest</title><style>{CSS}</style></head><body>"]
    p.append(f'<h1>Shadowfall: automated playtest</h1><div class="small">run {esc(base["date"])} · Godot {esc(base["godot"])} · seed {base["seed"]} · '
             f'kid model: react {model["react_ms"][0]:.0f}-{model["react_ms"][1]:.0f} ms, jump 0-{model["jump_late_frames"]} f late '
             f'(+{model["late_chance"]:.0%} very late), aim noise {model["aim_noise"]}, overhold {model["overhold_chance"]:.0%}, short hop {model["short_hop_chance"]:.0%}, '
             f'gives up after {KIDGIVE(kid)} knockouts or {model["area_minutes"]:.0f} min · pro = CaveRobot frame-perfect</div>')
    p.append(tiles(kid, pro, rows))
    if before_dir and (load(before_dir, "kid") or load(before_dir, "pro")):
        p.append(before_after(before_dir, kid, pro, label))
    for name, run in (extra or {}).items():            # another seed's kid run, as one line
        sm = summary(run)
        p.append(f'<div class="small"><b>{esc(name)}:</b> ' + " · ".join(f"{esc(k)} {esc(v)}" for k, v in sm.items()) + "</div>")
    # 1 difficulty
    p.append("<h2>1 · Difficulty curve (play order)</h2>")
    mark = lambda r: "✗" if r["kid"] and too_hard(r["kid"]) else ("?" if robot_cant(r["kid"]) and (not r["pro"] or robot_cant(r["pro"])) else "")
    p.append(bars(rows, [("kid hits", KID, lambda r: len(r["kid"]["hits"]) if r["kid"] else 0),
                         ("kid knockouts", RED, lambda r: len(r["kid"]["knockouts"]) if r["kid"] else 0),
                         ("pro hits", PRO, lambda r: len(r["pro"]["hits"]) if r["pro"] else 0)],
                  "Hits per place: ✗ = a kid gives up here · ? = the robot can't finish it (ropes, dash, wall climbs: not a difficulty reading)", marks=mark))
    # 2 rewards
    p.append("<h2>2 · Reward pacing (kid run)</h2>")
    p.append(bars(rows, [("longest gap s", "#8e6bbf", lambda r: max(reward_gaps(r["kid"]) or [0])),
                         ("median gap s", GREEN, lambda r: statistics.median(reward_gaps(r["kid"])) if reward_gaps(r["kid"]) else 0),
                         ("rewards", "#f0c040", lambda r: len([w for w in r["kid"]["rewards"] if w["kind"] != "lost gold"]) if r["kid"] else 0)],
                  f"Seconds between rewards (gem, chest, diamond, stone, shrine) and how many; > {int(REWARD_GAP_LONG)} s is long for 7-8", h=160))
    # 3 visuals
    shots = base.get("shots", [])
    p.append("<h2>3 · How it looks (every screenshot, play order)</h2>")
    if shots:
        p.append(dots(shots, "Brightness, colour and darkness per screen"))
        same = repeated(shots)
        p.append(f'<div class="small">mean brightness {statistics.mean(s["brightness"] for s in shots):.2f} · mean near-black {statistics.mean(s["near_black"] for s in shots):.0%} · '
                 f'too dark (> {TOO_DARK:.0%} near black): {sum(s["near_black"] > TOO_DARK for s in shots)}/{len(shots)} · look-alike pairs: {len(same)}</div>')
    else:
        p.append('<div class="small">no screenshots (headless run)</div>')
    # 4 story
    story = base["story"]
    total = sum(a["seconds"] for a in base["areas"]) + sum(l["seconds"] for l in base["legs"])
    p.append("<h2>4 · Story beats</h2>")
    p.append(timeline(story, max(total, max([s["t"] for s in story] + [1])), f"{len(story)} lines over the run"))
    by = {}
    for s in story:
        key = (s["where"], s["who"])
        by.setdefault(key, []).append(s)
    p.append("<table><tr><th>where</th><th>who</th><th>#</th><th>first line</th></tr>")
    for (where, who), ls in list(by.items())[:8]:
        p.append(f'<tr><td>{esc(where)}</td><td>{esc(who)}</td><td>{len(ls)}</td><td>{esc(ls[0]["text"][:110])}{"" if ls[0].get("shown", True) else " <b>(never shown)</b>"}</td></tr>')
    p.append("</table>")
    # 5 hardest
    p.append("<h2>5 · The 10 hardest spots for a kid</h2><table><tr><th></th><th>#</th><th>place</th><th>land</th><th>kid</th><th>pro</th><th>hits by cause (kid)</th><th>near misses</th><th>time kid/pro</th><th>why stopped</th></tr>")
    ranked = sorted([r for r in rows if r["kid"] and not robot_cant(r["kid"])], key=lambda r: -hardness(r["kid"]))[:10]
    for r in ranked:
        k, pr = r["kid"], r["pro"]
        shot = next((s for s in k["shots"] if "_hit" in s or "_ko" in s), k["shots"][0] if k["shots"] else "")
        c = ", ".join(f"{a} {n}" for a, n in sorted(causes(k).items(), key=lambda x: -x[1]))
        p.append(f'<tr><td>{thumb(shot, run_dir, out_dir, used)}</td><td>{r["order"]}</td><td>{esc(r["name"])}<div class="small">{esc(r["file"])}</div></td><td>{esc(r["land"])}</td>'
                 f'<td>{status(k)} {len(k["hits"])}h {len(k["knockouts"])}ko</td><td>{status(pr)} {len(pr["hits"]) if pr else "-"}h</td><td>{esc(c)}</td><td>{len(k["near_misses"])}</td>'
                 f'<td>{k["seconds"]:.0f}/{pr["seconds"] if pr else 0:.0f}s</td><td class="small">{esc(k["why"])[:60]}</td></tr>')
    p.append("</table>")
    # 6 fixes
    fixes = auto_fixes(rows, kid, pro)
    if findings_path and os.path.exists(findings_path):
        with open(findings_path) as f:
            fixes += json.load(f)["fixes"]
    fixes.sort(key=lambda f: -f["score"])
    p.append("<h2>6 · Ranked fix list, top 10 (waits for your go)</h2><table><tr><th>#</th><th></th><th>area</th><th>problem</th><th>evidence</th><th>proposed change</th><th>effort</th></tr>")
    by_area = {}
    for sh in base.get("shots", []):
        by_area.setdefault(sh["area"], []).append(sh["name"])
    for i, f in enumerate(fixes[:10], 1):
        names = by_area.get(f.get("where", ""), [])
        tagged = [sh["name"] for sh in base.get("shots", []) if f.get("shot_tag") and sh["tag"] == f["shot_tag"]]
        pick = f.get("shot") or (tagged[0] if tagged else "") or next((n for n in names if "_hit" in n or "_ko" in n), names[0] if names else "")
        p.append(f'<tr><td>{i}</td><td>{thumb(pick, run_dir, out_dir, used)}</td><td>{esc(f["area"])}<div class="small">{esc(f.get("where", ""))}</div></td><td>{esc(f["problem"])}</td><td class="small">{esc(f["evidence"])}</td><td>{esc(f["change"])}</td><td class="{f["effort"]}"><b>{f["effort"]}</b></td></tr>')
    p.append("</table>")
    if fixes[10:]:
        p.append('<div class="small">Also: ' + "; ".join(f'{esc(f["problem"])} ({f["effort"]})' for f in fixes[10:]) + "</div>")
    # what wasn't played
    legs = base["legs"]
    jumped = [l for l in legs if not l["walked"]]
    notes = base.get("notes", [])
    p.append("<h2>7 · Walked vs jumped, and notes</h2>")
    whys = {}
    for l in jumped:
        whys.setdefault(l["why"] or "the step didn't open it", []).append(l["to"].split("/")[-1].replace(".txt", ""))
    p.append(f'<div class="small">map legs walked {len(legs) - len(jumped)}/{len(legs)}. Jumped: ' +
             "; ".join(f'{esc(w)}: {esc(", ".join(t))}' for w, t in whys.items()) + "</div>")
    cant = [r for r in rows if robot_cant(r["kid"]) and (not r["pro"] or robot_cant(r["pro"]))]
    p.append(f'<div class="small"><b>Robot can\'t play {len(cant)} place(s)</b> (no difficulty reading; play by hand): ' +
             ", ".join(esc(r["name"]) for r in cant) + "</div>")
    given = [n.split("'")[1] for n in notes if "given by the playtester" in n]
    other = [n for n in notes if "given by the playtester" not in n]
    if given:
        other.insert(0, f"Light Stones given by the playtester so the journey goes on (not earned): {', '.join(given)}")
    p.append('<div class="small">Notes: ' + " · ".join(esc(n) for n in other) + "</div>")
    p.append("</body></html>")
    os.makedirs(os.path.join(out_dir, "thumbs"), exist_ok=True)
    for n in used:
        shutil.copy(os.path.join(run_dir, "shots", n + "_t.jpg"), os.path.join(out_dir, "thumbs", n + "_t.jpg"))
    with open(out_path, "w") as f:
        f.write("".join(p))
    return out_path, len(fixes)


def KIDGIVE(kid):
    return (kid or {}).get("model", {}).get("give_up_knockouts", 3)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--run", default=os.path.join(ROOT, "docs/teen/playtest/run"))
    ap.add_argument("--out", default=os.path.join(ROOT, "docs/teen/playtest/report.html"))
    ap.add_argument("--findings", default=os.path.join(HERE, "findings.json"))
    ap.add_argument("--before", default=None, help="an older run's folder: adds a before -> after table")
    ap.add_argument("--label", default="Before → after the fixes")
    ap.add_argument("--extra", nargs="*", default=[], help="name=path/to/run_kid.json: more runs, one line each")
    a = ap.parse_args()
    extra = {}
    for e in a.extra:
        name, path = e.split("=", 1)
        with open(path) as f:
            extra[name] = json.load(f)
    path, n = build(a.run, a.out, a.findings, a.before, a.label, extra)
    print(f"report: {path} ({n} fixes)")


if __name__ == "__main__":
    main()
