"""Collect area and Fmax of every fitted seed from build/char_<design>_s<seed>.

"fmax" is the lower of the logic limit and the device's 353 MHz minimum clock
period; "fmax_logic" is the logic limit alone. Area is for the instance "dut", without the wrapper registers. Writes results/agilex3.json.
"""
import json, pathlib, re, statistics as st

ROOT = pathlib.Path(__file__).resolve().parents[2]
NAMES = ["uncorrected", "corrected", "conventional", "corrected_merged", "uncorrected_merged"]


def row(path):
    """First numbers of the columns in the per-entity table row of the dut instance."""
    lines = path.read_text(errors="replace").splitlines()
    head = next(l for l in lines if "Compilation Hierarchy Node" in l and "Combinational ALUTs" in l)
    line = next(l for l in lines if re.match(r";\s+\|g\.dut\|", l))
    cols = [c.strip() for c in head.split(";")]
    vals = [c.strip() for c in line.split(";")]
    get = lambda k: float(vals[next(i for i, c in enumerate(cols) if c.startswith(k))].split()[0])
    return get


out = {}
for d, name in enumerate(NAMES):
    seeds = []
    for p in sorted(ROOT.glob(f"build/char_{d}_s*")):
        if '0 errors' not in ((p / 'sta.log').read_text(errors='replace') if (p / 'sta.log').exists() else ''):
            continue                                  # still running
        r = p / "output_files"
        fit, syn = row(r / "char.fit.place.rpt"), row(r / "char.syn.rpt")
        fmax = re.search(r"; ([\d.]+) MHz\s*; ([\d.]+) MHz\s*; clk", (r / "char.sta.rpt").read_text(errors="replace"))
        assert fit("DSP Blocks needed") == 0 and fit("M20Ks") == 0
        seeds.append({"seed": int(p.name.split("_s")[1]), "alm": fit("ALMs needed"), "alut": fit("Combinational ALUTs"),
                      "reg_fit": fit("Dedicated Logic Registers"), "reg_syn": syn("Dedicated Logic Registers"),
                      "fmax_logic": float(fmax[1]), "fmax": float(fmax[2])})
    if seeds:
        out[name] = {"seeds": seeds} | {k: {"median": st.median(s[k] for s in seeds), "min": min(s[k] for s in seeds),
                     "max": max(s[k] for s in seeds)} for k in ("alm", "alut", "reg_fit", "reg_syn", "fmax", "fmax_logic")}
(ROOT / "results/agilex3.json").write_text(json.dumps(out, indent=1))
for n, v in out.items():
    print(f"{n:20s} n={len(v['seeds'])} " + "  ".join(f"{k} {v[k]['median']:.0f} [{v[k]['min']:.0f}-{v[k]['max']:.0f}]" for k in ("alm", "alut", "reg_syn", "reg_fit", "fmax")))
