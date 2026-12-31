# Plywood case for the CPLD clock

Laser-cut case for 5 mm birch plywood, about 230 mm wide, 160 mm tall and 205 mm deep,
with a smoked acrylic window. The DCF77 antenna rod hangs inside under the top panel;
the arrow on top turns it ±90° and the knob locks it. Point the arrow at Frankfurt.

The logic board plugs onto the back of the display board. The display board is held by four
nylon M3 screws, through 3 mm holes that you drill, into nuts in the two front rails. The
DCF77 receiver module plugs into the 5-pin socket (JP4) and lies flat over the logic board; only the rod's
two leads run to it. The back comes off with four screws and leaves the boards in place.

![Preview](preview.png)

## Files

- `laser/*.svg`: parts laid out on 600 x 400 mm sheets, allowing for a 0.15 mm kerf
- `laser/dxf/`: one file per part, in mm at exact size, with no kerf allowance. `x4` means cut four
- `source/`: the model (Partdown text). `main.asm.txt` has the main sizes,
  `build_it.tab.txt` the shopping list and assembly steps

The laser files are exported for the sizes below. Changing a size means exporting them again.

## Drill the display board

Four 3 mm holes: 5.4 mm in from each short edge, 5 mm and 95 mm up from the button edge.
In `display.brd` only the ground plane lies within 5 mm of them. Use nylon screws, so that
nothing can short to it. `laser/dxf/optional-drill-guide_5mm_x1.dxf` is a guide: line it up
with the button edge and a short edge, and flip it over for the other end.

## Measure before cutting

| Size | Value | From |
|---|---|---|
| Plywood thickness | 5 mm | guess |
| Digit height above the board | 12 mm | photo, to about 1 mm |
| Button switch height | 7.3 mm | photo, to about 1 mm |
| Gap between the two boards | 12.5 mm | photo, to about 1 mm |
| Antenna rod | 10 x 60 mm | common size |
| Receiver module | 20 x 32 mm, lying flat over the logic board | size is a guess, but there is room to spare |
| Power socket hole | 11 mm | common size |

The case is 220 mm wide inside, for a 216.8 mm board. Cut a small test joint first.

## Power wiring

- Solder the 9 V + wire to F3's upper pad on the display board, the bare square just above
  the logic board's top edge, and - to the ground copper beside it. Check both with a meter.
  Do not use IC5 pin 1: it bypasses the fuse and Q4.
- F3 is drawn as 62 mA, which may be too small. Measure the current, fit a fuse rated
  just above it, and never bridge it.
- Check that all 40 pins line up before powering it. One row or pin off can short 5 V.

The design has not been built yet. Have someone qualified check it, especially the power
wiring, before use.
