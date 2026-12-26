' _SAVEIMAGE of the text screen after a graphics SCREEN: SCREEN 7 (40 columns of text), then SCREEN 0 and WIDTH 80, 25 as Mars-Rescue's exit screen does, with the size of the screen after each step and the PNG's size and checksum
$CONSOLE:ONLY
DIM s AS STRING
SCREEN 7
PRINT "x"
Sizes "screen 7"
SCREEN 0
Sizes "screen 0"
WIDTH 80, 25
Sizes "width 80, 25"
COLOR 12
PRINT "THANKS FOR PLAYING!"
COLOR 11
PRINT "Version v1.26.11.2022 ";
Save "t7a.png"
WIDTH 40, 25
Sizes "width 40, 25"
Save "t7b.png"
SCREEN 0
Sizes "screen 0 again"
Save "t7c.png"
SYSTEM

SUB Sizes (label AS STRING)
    DIM d AS LONG
    d = _DEST
    _DEST _CONSOLE
    PRINT label; ": width"; _WIDTH(d); "height"; _HEIGHT(d); "font"; _FONT(d)
    _DEST d
END SUB

SUB Save (fname AS STRING)
    DIM s AS STRING, d AS LONG
    IF _FILEEXISTS(fname) THEN KILL fname
    _SAVEIMAGE fname
    s = _READFILE$(fname)
    d = _DEST
    _DEST _CONSOLE
    PRINT fname; ": bytes"; LEN(s); "crc "; HEX$(_CRC32(s))
    _DEST d
    KILL fname
END SUB
