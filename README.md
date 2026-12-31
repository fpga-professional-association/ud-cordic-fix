# UD CORDIC with the mismatch-absorbing nano-rotation

A 16-bit rotator for Altera Agilex 3, built from the main idea in M. T. Khan, "Resolution Is Not Accuracy in
Direct-Bit-Controlled CORDIC Rotators" ([arXiv:2612.45688v1](https://arxiv.org/abs/2612.45688v1), 28 Dec 2026).

Some CORDIC rotators take every rotation direction straight from the angle bits. Nothing then corrects the small angle error
of each stage, and the errors add up. The paper removes most of that error with a 16-word table and one subtraction before the
last rotation. This project rebuilds it and checks the accuracy claim.

**Status: simulated, compiled, and run on an Arrow AXC3000 at 150 MHz. All three signatures match the model.** The paper used an AMD/Xilinx Kintex-7 and Vivado, so this is a port.
It can't confirm or refute the paper's area and speed figures.

## Accuracy

Error in degrees, worst case / RMS, with each design's constant gain removed.

| Rotator | Paper | This project |
|---|---|---|
| Uncorrected UD CORDIC | 0.155 / 0.091 | 0.155 / 0.091 |
| Corrected UD CORDIC | 0.033 / 0.016 | 0.033 / 0.016 |
| Conventional CORDIC, 12 stages | 0.031 / 0.016 | 0.031 / 0.016 |

The numbers come from 411,776 rotations: all 51,472 input angles, eight vectors each. The RTL matches the Python model on every
output bit. Our vectors have magnitudes from 0.50 to 0.90, and the paper's run from 0.5 to 1. Full data is in
`results/accuracy.json`.

With ideal arithmetic, the model also reproduces the "evaluated" row of the paper's Table II for 0 to 5 corrected stages to
within 0.001 degree.

## Area and timing on Agilex 3

A3CY100BM16AE7S, Quartus Prime Pro 26.1, DSP blocks off, 2.5 ns target, median of five seeds. Registers are counted after
synthesis. Per-seed data is in `results/agilex3.json`.

| Rotator | ALMs | Registers | Fmax, MHz (range) | Latency |
|---|---|---|---|---|
| Uncorrected, as in the paper | 725 | 446 | 215 (211-237) | 10 cycles, 46 ns |
| Corrected, as in the paper | 734 | 448 | 231 (227-237) | 10 cycles, 43 ns |
| Conventional | 415 | 679 | 353 (353-353) | 14 cycles, 40 ns |
| Uncorrected, merged stages | 431 | 446 | 319 (301-337) | 10 cycles, 31 ns |
| Corrected, merged stages | 439 | 448 | 319 (306-333) | 10 cycles, 31 ns |

None of these uses a DSP or M20K block. The conventional design stops at 353 MHz because of the device's minimum clock period.
Its logic alone reaches about 400 MHz.

What carried over from the paper, and what didn't:

- **Cheap correction: yes.** It costs 9 ALMs (1.3%). The paper reports 7 LUTs (0.9%) on Kintex-7.
- **Fewer registers and cycles than a conventional CORDIC: yes.** 34% fewer registers here, 42% in the paper.
- **Smaller than a conventional CORDIC: no.** The paper reports 4% fewer LUTs. Here the same structure needs 77% more ALMs.

The swap multiplexers in each stage cause most of that extra area. `ud_stage_merged.v` replaces them with an add/subtract and
gives the same output bits. It cuts the corrected rotator by 40%, which leaves it 6% larger than the conventional one.

### Board design

All three rotators plus the self-test use 2,194 ALMs (6%), no DSPs and no M20Ks. At 150 MHz, the worst slack over all four
timing corners is 0.217 ns for setup, 0.040 ns for hold, 4.290 ns for recovery and 0.286 ns for removal. No paths are
unconstrained. The Design Assistant flags two items: LED1 has no output delay (it's a slow indicator, set as a false path), and
the JTAG clock-group rule covers no paths.

## Layout

| Path | Contents |
|---|---|
| `rtl/ud_cordic.v` | The rotator. `CORRECT` turns the fix on, `MERGED` picks the stage style. Latency 10 |
| `rtl/ud_stage.v` | Stage as in the paper: swap x and y before and after to reverse direction |
| `rtl/ud_stage_merged.v` | Our variant: same output bits, with the direction folded into an add/subtract |
| `rtl/conv_cordic.v` | Conventional CORDIC for comparison. Latency 14 |
| `rtl/selftest.v` | On-chip test: all angles through all three rotators, 32-bit signature each |
| `model/cordic_model.py` | Bit-accurate model. Generates the expected outputs and checks the RTL's table |
| `tb/` | Self-checking testbench |
| `quartus/char/` | Compiles one rotator at a time, for area and Fmax over several seeds |
| `quartus/board/` | Self-test bitstream for the Arrow AXC3000 |
| `report/` | The written review and the script that builds it |

## Run it

```bash
bash run_sim.sh                     # Python with numpy, and Icarus Verilog
bash quartus/board/build.sh         # Quartus Prime Pro 26.1; builds cordic.sof, programs nothing
bash quartus/char/setup.sh 1        # 0 uncorrected, 1 corrected, 2 conventional, 3 and 4 merged stages
bash quartus/char/fit.sh 1 1        # design, seed
bash report/make_pdf.sh             # needs Chrome
```

`run_sim.sh` runs four simulations: normal, merged-stage variants, restart, and one with a deliberate fault. The last must fail,
which shows the checks can catch a wrong bit.

On the board, LED1 blinks slowly if all three signatures match and quickly if one doesn't. After programming,
`quartus_stp -t quartus/board/read_result.tcl` restarts the test and prints the signatures. The JTAG read-out from
2026-12-31 is in `results/hardware.txt`. The merged-stage variants aren't in the bitstream, so they are checked in simulation only.

A signature match means the hardware outputs almost certainly equal the model's, so the error figures above apply. The board
doesn't measure the error itself.

## Choices the paper leaves open

- The angle is rounded to 13 fractional bits after the quadrant rotation, using round(pi/2 * 2^13) = 12868.
- All rounding is half up, after every stage.
- The conventional CORDIC tracks its angle with 17 fractional bits.
- Inputs must satisfy |x + jy| <= 1 and the angle must lie in [-pi, pi). Other inputs are not checked or saturated.

## Left out

The canonical-signed-digit variants, the paper's second correction (magnitude equalization), and power.

## License

MIT for everything here. The method is Khan's, and the stage coefficients come from the UD CORDIC that the paper cites as
reference 21. No third-party code is included. The Altera IP is generated by `quartus/board/make_ip.sh` and isn't distributed.
