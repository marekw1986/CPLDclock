# Plywood case for the CPLD clock

Laser-cut case for 5 mm birch plywood, about 228 mm wide, 155 mm tall and 190 mm deep,
with a smoked acrylic window. The DCF77 antenna rod hangs inside under the top panel;
the arrow on top turns it ±90° and the knob locks it. Point the arrow at Frankfurt.

The logic board plugs straight onto the back of the display board, chip side to it, and
the two go in as one. The back comes off with four screws to reach the JTAG header.

![Preview](preview.png)

## Files

- `laser/*.svg`: parts laid out on 600 x 400 mm sheets, allowing for a 0.15 mm kerf
- `laser/dxf/`: one file per part, in mm at exact size, with no kerf allowance. `x4` means cut four
- `source/`: the model (Partdown text). `main.asm.txt` has the main sizes,
  `build_it.tab.txt` the shopping list and assembly steps

The laser files are exported for the sizes below. Changing a size means exporting them again.

## Measure before cutting

These sizes are guesses, because the board files don't give them:

| Size | Value |
|---|---|
| Plywood thickness | 5 mm |
| Digit height above the board | 16 mm |
| Button switch height | 4.3 mm |
| Antenna rod | 10 x 60 mm |
| Antenna receiver board | 34 x 16 mm |
| Gap between the two boards, plugged together | 11 mm |
| Height of the logic board's rear connectors | 8.5 mm |
| Power socket hole | 11 mm |

Cut a small test joint first.

## Power wiring

- Solder the 9 V + wire to pad 2 of F3 on the display board (the end nearer the board's
  top edge), and - to ground. Do not use IC5 pin 1: it bypasses the fuse and Q4.
- F3 is drawn as 62 mA, which may be too small. Measure the current, fit a fuse rated
  just above it, and never bridge it.
- Solder that wire before plugging the boards together: the logic board covers F3.
- Check that all 40 pins line up before powering it. One row or pin off can short 5 V.

The design has not been built yet. Have someone qualified check it, especially the power
wiring, before use.
