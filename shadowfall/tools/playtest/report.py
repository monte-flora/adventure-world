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

def auto_fixes(rows, kid, pro):
    fixes = []
    hard = [r for r in rows if r["kid"] and not robot_cant(r["kid"]) and hardness(r["kid"]) >= KID_HITS_HARD]
    stuck = [r for r in rows if r["kid"] and too_hard(r["kid"]) and r["pro"] and r["pro"]["completed"]]
    if stuck:
        names = ", ".join(r["name"] for r in stuck[:5])
        fixes.append({"area": "difficulty", "score": 10, "problem": f"A kid gets stuck in {len(stuck)} place(s) the pro beats",
                      "evidence": names, "change": "Add a lantern shrine (C) before the worst stretch and replace one hazard with a gap kids can see; keep the hard line as an optional side path", "effort": "S"})
    cause_tot = {}
    for r in rows:
        for c, n in causes(r["kid"]).items():
            cause_tot[c] = cause_tot.get(c, 0) + n
    if cause_tot:
        top = sorted(cause_tot.items(), key=lambda x: -x[1])[:3]
        fixes.append({"area": "difficulty", "score": 8, "problem": f"Most kid hits come from {top[0][0]}",
                      "evidence": ", ".join(f"{c} {n}" for c, n in top),
                      "change": f"Make {top[0][0]} easier to read and to time: a longer warning (TRAP_WARN), a wider safe window, or fewer in a row", "effort": "S"})
    if hard:
        fixes.append({"area": "difficulty", "score": 7, "problem": f"{len(hard)} cave(s) cost a kid ≥{KID_HITS_HARD} hits (or knockouts)",
                      "evidence": ", ".join(f'{r["name"]} {len(r["kid"]["hits"])}h/{len(r["kid"]["knockouts"])}ko' for r in sorted(hard, key=lambda r: -hardness(r["kid"]))[:5]),
                      "change": "Sort caves by the kid curve: easy ones first in each land; a spring (u) or shrine (C) at the midpoint", "effort": "M"})
    gaps = [(max(reward_gaps(r["kid"]) or [0]), r) for r in rows if r["kid"]]
    long = [(g, r) for g, r in gaps if g > REWARD_GAP_LONG]
    if long:
        fixes.append({"area": "rewards", "score": 7, "problem": f"{len(long)} cave(s) go >{int(REWARD_GAP_LONG)} s with nothing to pick up",
                      "evidence": ", ".join(f'{r["name"]} {g:.0f}s' for g, r in sorted(long, key=lambda x: -x[0])[:5]),
                      "change": "A gem ($) trail along the route every 10-15 s of walking, and a chest (T) before the hard part", "effort": "S"})
    lost = sum(1 for r in rows if r["kid"] for w in r["kid"]["rewards"] if w["kind"] == "lost gold")
    if lost:
        fixes.append({"area": "rewards", "score": 8, "problem": "A knockout takes all the kid's gold (the Lost Light)",
                      "evidence": f"gold lost {lost} time(s) in the kid run",
                      "change": "Turn on assist_keep_gold by default (the flag exists), or lose only half", "effort": "S"})
    shots = (kid or pro or {}).get("shots", [])
    dark = [s for s in shots if s["near_black"] > TOO_DARK or s["brightness"] < DIM]
    if dark:
        fixes.append({"area": "visuals", "score": 8, "problem": f"{len(dark)} of {len(shots)} screens are mostly near-black",
                      "evidence": ", ".join(sorted({s["area"] for s in dark}))[:160],
                      "change": "Raise the gloom floor for kids (cap gloom stage at 1), a bigger lantern radius, brighter cave backdrops", "effort": "M"})
    same = repeated(shots)
    if same:
        fixes.append({"area": "visuals", "score": 4, "problem": f"{len(same)} screen pair(s) look nearly the same",
                      "evidence": "; ".join(f"{a['area']} ≈ {b['area']}" for a, b in same[:4]),
                      "change": "Give each cave a painted backdrop (levels/polish/) or a theme prop so it reads as a new place", "effort": "L"})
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
    return f'<img src="thumbs/{esc(name)}_t.jpg" width="120" height="68" alt="">'


def build(run_dir, out_path, findings_path):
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
    for (where, who), ls in list(by.items())[:24]:
        p.append(f'<tr><td>{esc(where)}</td><td>{esc(who)}</td><td>{len(ls)}</td><td>{esc(ls[0]["text"][:150])}{"" if ls[0].get("shown", True) else " <b>(never shown)</b>"}</td></tr>')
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
    p.append("<h2>6 · Ranked fix list (waits for your go)</h2><table><tr><th>#</th><th>area</th><th>problem</th><th>evidence</th><th>proposed change</th><th>effort</th></tr>")
    for i, f in enumerate(fixes, 1):
        p.append(f'<tr><td>{i}</td><td>{esc(f["area"])}</td><td>{esc(f["problem"])}</td><td class="small">{esc(f["evidence"])}</td><td>{esc(f["change"])}</td><td class="{f["effort"]}"><b>{f["effort"]}</b></td></tr>')
    p.append("</table>")
    # what wasn't played
    legs = base["legs"]
    jumped = [l for l in legs if not l["walked"]]
    notes = base.get("notes", [])
    p.append("<h2>7 · Walked vs jumped, and notes</h2>")
    p.append(f'<div class="small">map legs walked {len(legs) - len(jumped)}/{len(legs)}. Jumped: ' +
             "; ".join(f'{esc(l["to"])} ({esc(l["why"])})' for l in jumped[:20]) + "</div>")
    cant = [r for r in rows if robot_cant(r["kid"]) and (not r["pro"] or robot_cant(r["pro"]))]
    p.append(f'<div class="small"><b>Robot can\'t play {len(cant)} place(s)</b> (no difficulty reading; play by hand): ' +
             "; ".join(f'{esc(r["name"])} ({esc((r["pro"] or r["kid"])["why"])[:50]})' for r in cant) + "</div>")
    p.append("<ul class='small'>" + "".join(f"<li>{esc(n)}</li>" for n in notes) + "</ul>")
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
    a = ap.parse_args()
    path, n = build(a.run, a.out, a.findings)
    print(f"report: {path} ({n} fixes)")


if __name__ == "__main__":
    main()
