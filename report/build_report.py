"""Build the paper review as a web page and a print page from the files in results/.

Writes report/index.html (site page) and report/print.html.
"""
import json, pathlib

HERE = pathlib.Path(__file__).resolve().parent
A = json.loads((HERE.parent / "results/accuracy.json").read_text())
R = json.loads((HERE.parent / "results/agilex3.json").read_text())
assert all(len(r["seeds"]) == 5 for r in R.values()) and len(R) == 5, "seed runs missing"
alm = {k: r["alm"]["median"] for k, r in R.items()}
mhz = {k: r["fmax"]["median"] for k, r in R.items()}
reg = {k: r["reg_syn"]["median"] for k, r in R.items()}
pct = lambda a, b: f"{abs(a / b - 1) * 100:.0f}"
FIX, RAW, CONV, MFIX, MRAW = "corrected", "uncorrected", "conventional", "corrected_merged", "uncorrected_merged"
cost = alm[FIX] - alm[RAW]
u, c, v = A["uncorrected"], A["corrected"], A["conventional"]
f3 = lambda x: f"{x:.3f}"
PAPER = "https://arxiv.org/abs/2612.45688v1"
REPO = "https://github.com/fpga-professional-association/ud-cordic-fix"
TITLE = "Resolution and accuracy in direct-bit CORDIC rotators"


def n(i):
    return f'<sup><a href="#n{i}">{i}</a></sup>'


def profile_svg():
    X0, X1, Y0, Y1, top = 50, 498, 236, 28, 0.16
    lo, hi = -6434 / 8192, 6434 / 8192
    px = lambda t: X0 + (t - lo) / (hi - lo) * (X1 - X0)
    py = lambda e: Y0 - e / top * (Y0 - Y1)
    def step(vals):
        w = (X1 - X0) / 50
        d = f"M{X0} {py(vals[0]):.1f}"
        for i, e in enumerate(vals):
            d += f"V{py(e):.1f}H{X0 + (i + 1) * w:.1f}"
        return d
    P = A["max_error_deg_in_50_bins"]
    o = ['<svg viewBox="0 0 640 286" role="img" aria-labelledby="f1t f1d">',
         '<title id="f1t">Largest rotation error against angle</title>',
         f'<desc id="f1d">Two step lines over the angle left after the quadrant rotation, from -0.785 to 0.785 radians. '
         f'The uncorrected rotator varies between {min(P["uncorrected"]):.2f} and {max(P["uncorrected"]):.3f} degrees. '
         f'The corrected rotator stays between {min(P["corrected"]):.3f} and {max(P["corrected"]):.3f} degrees, close to the '
         'stated resolution of 0.028 degrees, drawn as a dashed line.</desc>',
         '<g font-size="16" fill="var(--color-fg-muted)">']
    for e in (0, 0.05, 0.10, 0.15):
        o.append(f'<path d="M{X0} {py(e):.1f}H{X1}" stroke="var(--color-border)"/>'
                 f'<text x="{X0 - 8}" y="{py(e) + 4:.1f}" text-anchor="end">{e:.2f}</text>')
    for t in (-0.5, 0, 0.5):
        o.append(f'<text x="{px(t):.1f}" y="{Y0 + 20}" text-anchor="middle">{t:g}</text>')
    o.append(f'<text x="{(X0 + X1) / 2}" y="{Y0 + 42}" text-anchor="middle">Angle after the quadrant rotation (rad)</text>'
             f'<text x="{X0 - 46}" y="15">Largest error (degrees)</text></g>')
    o.append(f'<path d="M{X0} {py(0.028):.1f}H{X1}" stroke="var(--color-fg-muted)" stroke-dasharray="4 4" fill="none"/>')
    o.append(f'<path d="{step(P["uncorrected"])}" stroke="var(--color-accent)" stroke-width="2" fill="none"/>')
    o.append(f'<path d="{step(P["corrected"])}" stroke="var(--color-fg)" stroke-width="2" fill="none"/>')
    o.append('<g font-size="17" fill="var(--color-fg)">'
             f'<text x="{X1 + 10}" y="{py(0.098) + 4:.1f}">Uncorrected</text>'
             f'<text x="{X1 + 10}" y="{py(0.040):.1f}">Corrected</text>'
             f'<text x="{X1 + 10}" y="{py(0.019):.1f}" fill="var(--color-fg-muted)">Stated: 0.028</text></g></svg>')
    return "".join(o)


def blocks_svg():
    box = lambda x, y, w, h, a, b="", new=False: (
        f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="var(--color-code-bg)" '
        f'stroke="var(--color-{"accent" if new else "fg-muted"})" stroke-width="{2 if new else 1}"/>'
        f'<text x="{x + w / 2}" y="{y + (h / 2 + 4 if not b else h / 2 - 3)}" text-anchor="middle" font-size="16" font-weight="600">{a}</text>'
        + (f'<text x="{x + w / 2}" y="{y + h / 2 + 16}" text-anchor="middle" font-size="15" fill="var(--color-fg-muted)">{b}</text>' if b else ""))
    ln = lambda d: f'<path d="{d}" fill="none" stroke="var(--color-fg)" marker-end="url(#a2)"/>'
    return ('<svg viewBox="0 0 640 236" role="img" aria-labelledby="f2t f2d" fill="var(--color-fg)">'
        '<title id="f2t">The corrected rotator</title>'
        '<desc id="f2d">x, y and the angle enter a quadrant rotation, then seven micro-rotations, a nano-rotation and output rounding. '
        'The top seven bits of the reduced angle set the directions of the micro-rotations. The top four also address a 16-word table. '
        'The table output is subtracted from the low angle bits to give the nano-rotation index. The table and the subtractor are the added parts.</desc>'
        '<defs><marker id="a2" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto"><path d="M0 0L10 5L0 10z" fill="var(--color-fg)"/></marker></defs>'
        + box(58, 20, 104, 56, "Quadrant", "1 cycle") + box(200, 20, 150, 56, "7 micro-rotations", "7 cycles")
        + box(388, 20, 124, 56, "Nano-rotation", "1 cycle") + box(550, 20, 80, 56, "Round", "1 cycle")
        + box(200, 138, 150, 56, "Error table", "16 words", True) + box(388, 138, 124, 56, "Subtract", "low bits", True)
        + '<text x="4" y="53" font-size="16">x, y, &#952;</text>'
        + ln("M48 48H56") + ln("M162 48H198") + ln("M350 48H386") + ln("M512 48H548")
        + ln("M110 76V166H198") + ln("M110 106H275V78") + ln("M350 166H386") + ln("M450 138V78") + ln("M110 166V220H450V196")
        + '<g font-size="15" fill="var(--color-fg-muted)"><text x="118" y="100">7 direction bits</text>'
        '<text x="118" y="160">top 4</text><text x="118" y="214">7 low bits</text><text x="458" y="112">index k</text></g></svg>')


quartus_takeaway = (
    f"On an Altera Agilex 3 the correction is cheap, at {cost:.0f} adaptive logic modules (ALMs) or {cost / alm[RAW] * 100:.1f} percent. "
    f"The paper&rsquo;s small area advantage over a conventional CORDIC does not carry over. The corrected rotator needs "
    f"{pct(alm[FIX], alm[CONV])} percent more ALMs. Rewriting its stages, with identical outputs, cuts the gap to {pct(alm[MFIX], alm[CONV])} percent.")


def area_row(label, k, lat):
    return (f'            <tr><th scope="row">{label}</th><td>{alm[k]:.0f}</td><td>{reg[k]:.0f}</td>'
            f'<td>{mhz[k]:.0f}</td><td>{lat / mhz[k] * 1000:.0f}</td></tr>')


quartus_section = f"""
        <h3>Area and speed</h3>
        <p>The paper reports that the correction adds 7 look-up tables (0.9 percent) on an AMD/Xilinx Kintex-7, and that the corrected rotator is 4 percent smaller than the conventional one.{n(1)} The review compiled each design for an Agilex 3 A3CY100BM16AE7S in Quartus Prime Pro 26.1, with multiplier blocks turned off. Each result is the median of five placement seeds, and the repository has every run.</p>
        <table>
          <caption class="small">Agilex 3 results, median of five seeds</caption>
          <thead><tr><th scope="col">Rotator</th><th scope="col">ALMs</th><th scope="col">Registers</th><th scope="col">Clock (MHz)</th><th scope="col">Delay (ns)</th></tr></thead>
          <tbody>
{area_row("Uncorrected", RAW, 10)}
{area_row("Corrected", FIX, 10)}
{area_row("Conventional", CONV, 14)}
{area_row("Corrected, rewritten", MFIX, 10)}
          </tbody>
        </table>
        <p class="small">Registers are counted after synthesis. Delay is latency in cycles divided by the median clock rate. The conventional design is held to {mhz[CONV]:.0f} MHz by the device&rsquo;s minimum clock period; its logic alone reaches about {R[CONV]['fmax_logic']['median']:.0f} MHz.</p>
        <p>The correction stays cheap. The comparison with the conventional design does not hold. The corrected rotator needs {alm[FIX]:.0f} ALMs against {alm[CONV]:.0f}, and its clock is slower. It keeps its advantage in registers and in cycles.</p>
        <h3>Where the area goes</h3>
        <p>To turn backward, each stage swaps x and y before and after its additions. On Agilex 3 those multiplexers need logic of their own. A six-input look-up table on the Kintex-7 may absorb some of that work, which would explain the paper&rsquo;s different result. This review did not test that.</p>
        <p>The swap is unnecessary. Expanding it shows that the direction can choose between adding and subtracting instead. The rewritten stages give the same output bits on all {A["vectors"]:,} rotations and cut the corrected rotator to {alm[MFIX]:.0f} ALMs, {pct(alm[MFIX], alm[FIX])} percent fewer.{n(3)} It is still slightly larger than the conventional design, with {pct(reg[MFIX], reg[CONV])} percent fewer registers and the shortest delay in the table.</p>"""

OPEN = f"""
      <p class="chapter__tab">02</p>
      <h1 class="chapter__title">{TITLE}</h1>
      <div class="chapter__open">
        <section class="takeaways">
          <h2>Key takeaways</h2>
          <ul>
            <li>The accuracy claim holds in a separate implementation. Worst-case error falls from {f3(u["max_deg"])} to {f3(c["max_deg"])} degrees. The paper reports 0.155 and 0.033.</li>
            <li>Stated resolution can hide most of the error in this class of rotator. The uncorrected design states 0.028 degrees and misses it by a factor of {u["max_deg"] / 0.028:.1f}.</li>
            <li>{quartus_takeaway}</li>
          </ul>
        </section>
        <section>
          <h2>Overview</h2>
          <p>A rotator turns a two-dimensional vector by a given angle. Radios, radar and motor controllers do this constantly. The coordinate rotation digital computer (CORDIC) does it with shifts and additions, which suits a field-programmable gate array (FPGA) that has few multipliers to spare.</p>
          <p>A conventional CORDIC tracks the angle still to be turned, so each stage corrects the one before. Newer designs read every direction straight from the bits of the angle and drop that tracking. They are shorter, but nothing corrects their small angle errors.</p>
          <p>Mohd Tasleem Khan of Heriot-Watt University measured the consequence and proposed a small fix.{n(1)} This review rebuilds the fix and checks it.</p>
          <p class="small">Verdict: <strong>Ported</strong>. The target device and tool differ from the paper&rsquo;s. Published 2026-12-31. Not peer reviewed. AI assisted in writing this review and its code.</p>
        </section>
      </div>
"""

KEY = f"""
      <section class="chapter__body">
        <h2>Key developments</h2>
        <h3>Where the error comes from</h3>
        <p>The uniformly distributed (UD) CORDIC treats its stages as rotations by exactly 1/2, 1/4, 1/8 radian and so on.{n(2)} The real stages use small integer coefficients, such as 64 + j35, that miss those angles slightly. The second stage misses by 0.00129 radian, the most of any.</p>
        <p>The directions are fixed before the first rotation, so for some angles every miss has the same sign and they add. The sum is 0.00215 radian, or 0.123 degrees. The final small rotation leaves up to 0.028 degrees more. That second number is the one usually quoted.</p>
        <figure>
          <p class="small"><strong>Figure 2.1</strong> The correction removes the angle-dependent error</p>
          {profile_svg()}
          <figcaption>Source: this review, register-level simulation of {A["vectors"]:,} rotations, worst case in 50 angle intervals. The conventional CORDIC, omitted here, peaks at {f3(v["max_deg"])} degrees.</figcaption>
        </figure>
        <h3>The correction</h3>
        <p>The first four stages cause nearly all of the error, and their directions depend on only four bits. A 16-word table therefore holds every possible value. One subtraction removes it from the leftover angle before the last rotation. The table works beside the first stage, so latency stays at 10 cycles.</p>
        <figure>
          <p class="small"><strong>Figure 2.2</strong> A table and a subtractor, outlined in blue, are the only additions</p>
          {blocks_svg()}
          <figcaption>Source: this review, after Khan.</figcaption>
        </figure>
        <h3>What was rebuilt</h3>
        <p>Three 16-bit rotators were first written from the paper&rsquo;s equations: uncorrected, corrected, and a conventional 12-stage CORDIC. The paper links no code. A Python model predicts every output bit.{n(3)} Simulation matched it on all {A["vectors"]:,} rotations, covering all 51,472 input angles with eight vectors each.</p>
        <table>
          <caption class="small">Error in degrees, worst case and root mean square (RMS)</caption>
          <thead><tr><th scope="col">Rotator</th><th scope="col">Paper</th><th scope="col">Review</th></tr></thead>
          <tbody>
            <tr><th scope="row">Uncorrected</th><td>0.155 / 0.091</td><td>{f3(u["max_deg"])} / {f3(u["rms_deg"])}</td></tr>
            <tr><th scope="row">Corrected</th><td>0.033 / 0.016</td><td>{f3(c["max_deg"])} / {f3(c["rms_deg"])}</td></tr>
            <tr><th scope="row">Conventional</th><td>0.031 / 0.016</td><td>{f3(v["max_deg"])} / {f3(v["rms_deg"])}</td></tr>
          </tbody>
        </table>
        <p>The test vectors differ from the paper&rsquo;s. Theirs have magnitudes from 0.5 to 1. These run from 0.50 to 0.90, because that range is cheap to generate on the chip.</p>
{quartus_section}
        <h3>Hardware test</h3>
        <p>The first three rotators ran on an Arrow AXC3000 board at 150 MHz. The chip generated all {A["vectors"]:,} rotations and reduced each output stream to a 32-bit signature. All three signatures matched the model, so the hardware outputs are almost certainly the simulated ones.{n(3)} The board does not measure the error itself.</p>
        <h3>What was not tested</h3>
        <p>The rewritten stages were checked in simulation only. This review also skips power, the paper&rsquo;s canonical-signed-digit variants, and its second correction.</p>
      </section>
"""

REST = f"""
      <section class="chapter__body">
        <h2>Over the horizon</h2>
        <h3>Checking other rotators</h3>
        <p>The analysis needs only the stage coefficients. Anyone using a rotator with directions fixed in advance can add up its stage mismatches in a few lines of code before simulating anything. The paper finds a larger gap in an eight-stage variant: about 25 times its stated resolution.{n(1)} This review did not check that figure.</p>
        <h3>Choosing coefficients and table together</h3>
        <p>The paper names one next step: choosing the stage coefficients and the table jointly for a target error. With the table in place, a stage no longer needs an accurate angle, only a constant gain. That could allow cheaper coefficients in the first three stages. It is untested.</p>
      </section>

      <section class="chapter__body">
        <h2>Policy issues</h2>
        <h3>Reporting accuracy</h3>
        <p>Resolution describes the last stage. Accuracy describes the whole circuit. A datasheet or paper that gives only the first invites a wrong choice. End-to-end worst-case error, over all input angles, is a better requirement, and this review computed it for 411,776 rotations on a desktop computer.</p>
        <h3>Open code</h3>
        <p>The paper leaves some choices unstated, including the conventional design&rsquo;s angle width. This review used 17 fractional bits. Published code would remove the guesswork.</p>
      </section>

      <section class="chapter__body">
        <h2>Notes</h2>
        <ol class="notes">
          <li id="n1">Mohd Tasleem Khan, &ldquo;<a href="{PAPER}">Resolution Is Not Accuracy in Direct-Bit-Controlled CORDIC Rotators</a>,&rdquo; arXiv:2612.45688v1, December 28, 2026. The paper&rsquo;s error and area figures are from Table IV.</li>
          <li id="n2">The UD CORDIC is prior work by others. The paper cites it as reference 21 and takes the coefficients from it.</li>
          <li id="n3">Code, model, testbench and scripts: <a href="{REPO}">fpga-professional-association/ud-cordic-fix</a>.</li>
        </ol>
        <h3>Contributors</h3>
        <p>FPGA Professional Association. Implementation, simulation and text prepared with Claude Code. The author of the paper was not contacted before publication.</p>
      </section>
"""

DESC = (f"A rebuild of arXiv 2612.45688: a 16-word table cuts the worst-case error of a direct-bit CORDIC rotator "
        f"from {f3(u['max_deg'])} to {f3(c['max_deg'])} degrees, with area, speed and a hardware test on Agilex 3.")
nav = [("/", "Home"), ("/about.html", "About"), ("/resources.html", "Resources"), ("/tools.html", "Tools"),
       ("/research/", "Paper reviews"), ("/blog.html", "Blog"), ("/contribute.html", "Contribute")]
NAV = "\n".join(f'        <li><a href="{h}"{" aria-current=" + chr(34) + "page" + chr(34) if h == "/research/" else ""}>{t}</a></li>' for h, t in nav)
SITE = f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>CORDIC resolution and accuracy &mdash; FPGA PA</title>
  <meta name="description" content="{DESC}">
  <link rel="icon" type="image/svg+xml" href="/assets/favicon.svg">
  <link rel="stylesheet" href="/styles.css">
  <meta property="og:title" content="{TITLE}">
  <meta property="og:description" content="{DESC}">
  <meta property="og:type" content="article">
</head>
<body>

<a class="skip-link" href="#main">Skip to main content</a>

<header class="site-header">
  <div class="site-header__inner">
    <a class="site-header__brand" href="/">FPGA PA</a>
    <nav class="site-nav" aria-label="Main">
      <ul>
{NAV}
      </ul>
    </nav>
  </div>
</header>

<main id="main" class="site-main">
  <div class="container container--landing">
    <article class="chapter">
{OPEN}{KEY}{REST}
    </article>
  </div>
</main>

<footer class="site-footer">
  <div class="site-footer__inner">
    <p class="site-footer__contact">Contact: <a href="mailto:contact@fpgapa.org">contact@fpgapa.org</a></p>
    <p>Code: <a href="https://github.com/fpga-professional-association/fpgapa_website/blob/main/LICENSE">MIT</a>. Content: <a href="https://creativecommons.org/licenses/by/4.0/">CC BY 4.0</a>. <a href="https://github.com/fpga-professional-association/fpgapa_website">Source on GitHub</a>.</p>
  </div>
</footer>

</body>
</html>
"""
PRINT = f"""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><title>{TITLE}</title><style>
{(HERE / "print.css").read_text()}
</style></head><body>
<section class="cover">
  <div class="band"><p class="org">FPGA PROFESSIONAL ASSOCIATION</p><p class="big">PAPER REVIEWS<br>2026</p>
  <p class="sub">Published FPGA claims, rebuilt and checked</p></div>
  <div class="credit"><b>REVIEW 02</b> {TITLE}<br><b>PAPER</b> M. T. Khan, arXiv:2612.45688</div>
  <div class="art">{profile_svg().replace("f1t", "c1t").replace("f1d", "c1d")}</div>
  <div class="foot">fpgapa.org</div>
</section>
<article class="chapter">{OPEN}{KEY}{REST}
<p class="colophon">Content licensed CC BY 4.0. This publication reflects updates through December 31, 2026. Layout modeled on the chapter format of the Stanford Emerging Technology Review; not affiliated with Stanford University.</p>
</article></body></html>"""
(HERE / f"index.html").write_text(SITE, encoding="utf-8", newline="\n")
(HERE / f"print.html").write_text(PRINT, encoding="utf-8", newline="\n")
print("wrote", f"index.html", len(SITE), "bytes")
