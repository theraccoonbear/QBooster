' PAINT with a tile pattern on text images (SCREEN 0 page 0, a _NEWIMAGE mode 0 image and the console): a start at (0, 0) writes the tile's first value over the first cell's character byte, any other start writes nothing, a border equal to that byte stops it, STEP and the graphics cursor
$CONSOLE:ONLY
DIM m AS _MEM, img AS LONG

SUB Cells (im AS LONG, title AS STRING)
    DIM m AS _MEM, k AS INTEGER, sv AS LONG
    sv = _DEST
    m = _MEMIMAGE(im)
    _DEST _CONSOLE
    PRINT title;
    FOR k = 0 TO 5
        PRINT _MEMGET(m, m.OFFSET + k, _UNSIGNED _BYTE);
    NEXT k
    PRINT
    _DEST sv
END SUB

_DEST 0
PAINT (1, 0), CHR$(&HF0)
Cells 0, "page 0 at (1, 0)"
PAINT (0, 1), CHR$(&HF0)
Cells 0, "page 0 at (0, 1)"
PAINT (0, 0), CHR$(&HF0) + CHR$(&H8F)
Cells 0, "page 0 at (0, 0)"
PAINT (0, 0), CHR$(&H81) + CHR$(0) + CHR$(&H80), 3
Cells 0, "page 0, border 3"
PAINT (0, 0), CHR$(&H81) + CHR$(0) + CHR$(&H80), 14
Cells 0, "page 0, border 14"
PAINT (0.4, -0.4), CHR$(0) + CHR$(0) + CHR$(0) + CHR$(&H80)
Cells 0, "page 0 at (0.4, -0.4)"
PAINT STEP(0, 0), CHR$(&H80) + CHR$(&H80) + CHR$(&H80) + CHR$(&H80), 65536 + 8
Cells 0, "page 0, STEP and border 65544"
img = _NEWIMAGE(4, 3, 0)
_DEST img
PAINT (0, 0), CHR$(&HFF) + CHR$(&HFF) + CHR$(2) + CHR$(3)
Cells img, "text image"
PAINT (3, 2), CHR$(1)
Cells img, "text image at (3, 2)"
PAINT (9, 9), CHR$(1)
_DEST _CONSOLE
PAINT (0, 0), CHR$(&H55)
Cells _CONSOLE, "console"
SYSTEM
