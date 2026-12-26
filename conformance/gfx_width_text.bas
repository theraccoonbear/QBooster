' WIDTH on a SCREEN 0 text screen (qbsub_width, mode 0): width and height, width only, height only, every font the sizes choose (16 for up to 42 rows, 14 up to 49, 8 beyond, the double-width ones for 40 columns or fewer), a request for the current size, the colours kept and the text cleared, after a graphics SCREEN, and an error for a size of 0
$CONSOLE:ONLY
ON ERROR GOTO oops
SCREEN 7
SCREEN 0
Sizes "start (40 columns after SCREEN 7)"
WIDTH 80, 25
Sizes "80, 25"
WIDTH 80, 25
Sizes "80, 25 (current size)"
WIDTH 40, 25
Sizes "40, 25"
WIDTH 80
Sizes "80 (height kept)"
WIDTH 80, 43
Sizes "80, 43"
WIDTH 40
Sizes "40 (height kept)"
WIDTH 80, 50
Sizes "80, 50"
WIDTH , 25
Sizes ", 25 (width kept)"
WIDTH 40, 50
Sizes "40, 50"
WIDTH , 43
Sizes ", 43"
WIDTH 80, 42
Sizes "80, 42"
WIDTH 80, 49
Sizes "80, 49"
WIDTH 100, 25
Sizes "100, 25"
WIDTH 20, 10
Sizes "20, 10"
WIDTH 80, 25
COLOR 14, 1
PRINT "kept";
Cell "before WIDTH"
WIDTH 80, 30
Sizes "80, 30 after COLOR 14, 1"
Cell "after WIDTH"
PRINT "x";
Cell "PRINT after WIDTH"
WIDTH 0, 25
WIDTH 80, 0
WIDTH -5
WIDTH
WIDTH ,
SCREEN 7
Sizes "screen 7"
SCREEN 0
Sizes "screen 0 after 7"
WIDTH 80, 25
Sizes "80, 25 after 7"
SYSTEM

SUB Cell (label AS STRING)
    DIM d AS LONG
    d = _DEST
    _SOURCE d
    _DEST _CONSOLE
    PRINT label; ": char"; SCREEN(1, 1); "attr"; SCREEN(1, 1, 1); "default colour"; _DEFAULTCOLOR(d); _BACKGROUNDCOLOR(d)
    _DEST d
END SUB

SUB Sizes (label AS STRING)
    DIM d AS LONG
    d = _DEST
    _DEST _CONSOLE
    PRINT label; ": width"; _WIDTH(d); "height"; _HEIGHT(d); "font"; _FONT(d); "csr"; CSRLIN; POS(0)
    _DEST d
END SUB

oops:
_DEST _CONSOLE
PRINT "error"; ERR; "at line"; _ERRORLINE
_DEST 0
RESUME NEXT
