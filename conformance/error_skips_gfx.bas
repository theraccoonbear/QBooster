' Which graphics statements act when one of their operands has raised an error (a subscript out of range)
$CONSOLE:ONLY
DEFLNG A-Z
DIM SHARED e(9) AS LONG, s0(9) AS STRING
DIM g(999) AS LONG, spr(2000) AS INTEGER, pal(255) AS LONG
ON ERROR GOTO fail
im = _NEWIMAGE(320, 200, 256): im2 = _NEWIMAGE(16, 16, 256): i32 = _NEWIMAGE(16, 16, 32): t1 = _NEWIMAGE(8, 8, 256): t2 = _NEWIMAGE(8, 8, 256)
_DEST im2: CLS , 7: _DEST t1: CLS , 7: _DEST im: _SOURCE im
GET (0, 0)-(9, 9), spr(0)
' the comments: the number after the error of a statement that does nothing, and of one that acts
n "PSET": PSET (e(99) + 5, 5), 3: r POINT(5, 5) '0 or 3
n "PSET STEP": PSET (100, 90), 1: PSET STEP(e(99) + 5, 0), 3: r POINT(105, 90) '0 or 3
n "PSET colour": PSET (6, 5), e(99) + 3: r POINT(6, 5) '0 or 3
n "PRESET": PRESET (e(99) + 7, 5), 3: r POINT(7, 5) '0 or 3
n "LINE": LINE (e(99) + 1, 11)-(9, 11), 3: r POINT(5, 11) '0 or 3
n "LINE B": LINE (1, 12)-(e(99) + 9, 14), 3, B: r POINT(5, 12) '0 or 3
n "LINE BF": LINE (1, 15)-(9, 17), e(99) + 3, BF: r POINT(5, 16) '0 or 3
n "LINE style": LINE (1, 90)-(9, 90), 3, , e(99) + -1: r POINT(5, 90) '0 or 3
n "CIRCLE": CIRCLE (e(99) + 50, 50), 10, 3: r POINT(60, 50) '0 or 3
n "CIRCLE radius": CIRCLE (50, 50), e(99) + 20, 3: r POINT(70, 50) '0 or 3
n "PAINT": PAINT (e(99) + 200, 150), 3: r POINT(210, 150): CLS '0 or 3
n "PAINT tile": PAINT (200, 150), CHR$(255) + s0(99), 3: r POINT(210, 150): CLS '0 or 15
n "DRAW": DRAW "C3R" + s0(99) + "50": r POINT(165, 100) '0 or 3
n "CLS": PSET (5, 5), 3: CLS e(99): r POINT(5, 5) '3 or 0
n "CLS colour": CLS , e(99) + 4: r POINT(6, 6) '0 or 4
n "PUT": PUT (e(99), 0), spr(0), PRESET: r POINT(6, 6) '0 or 255
n "PUT array": PUT (0, 0), spr(e(99) + e(9)), PRESET: r POINT(6, 6) '0 or 255
n "GET": LINE (0, 0)-(9, 9), 7, BF: GET (e(99), 0)-(9, 9), g(0): r (g(1) <> 0): CLS '0 or -1
n "_PUTIMAGE": _PUTIMAGE (e(99), 0), im2: r POINT(5, 5) '0 or 7
n "_PRINTSTRING": _PRINTSTRING (e(99), 0), CHR$(219): r POINT(5, 5) '7 or 15
n "_PRINTSTRING text": _PRINTSTRING (0, 0), CHR$(219) + s0(99): r POINT(5, 5) '7 or 15
n "PRINT": PRINT "x"; e(99); "x": r POS(0): CLS
n "LOCATE": LOCATE 5, e(99) + 5: r CSRLIN '1 or 5
n "COLOR": COLOR e(99) + 3: r _DEFAULTCOLOR: COLOR 15 '15 or 3
n "_PRINTMODE": _PRINTMODE _KEEPBACKGROUND, e(99) + im2: r _PRINTMODE(im2) '3 or 1
n "_PALETTECOLOR": _PALETTECOLOR e(99) + 5, _RGB32(9, 9, 9): r _PALETTECOLOR(5) AND 255 '170 or 9
n "_PALETTECOLOR value": _PALETTECOLOR 5, _RGB32(9, 9, e(99) + 9): r _PALETTECOLOR(5) AND 255 '170 or 9
n "PALETTE": PALETTE e(99) + 5, 63: r _PALETTECOLOR(5) AND 255 '170 or 0
n "PALETTE USING": PALETTE USING pal(e(99)): r _PALETTECOLOR(5) AND 255 '170 or 0
_PALETTECOLOR 5, _RGB32(1, 2, 3), im2
n "_COPYPALETTE": _COPYPALETTE e(99) + im2, im: r _PALETTECOLOR(5) AND 255 '170 or 3
n "_BLEND": _DONTBLEND i32: _BLEND e(99) + i32: r _BLEND(i32) '0 or -1
_BLEND i32
n "_DONTBLEND": _DONTBLEND e(99) + i32: r _BLEND(i32) '-1 or 0
n "PCOPY": PCOPY e(99) + t1, t2: _SOURCE t2: r POINT(3, 3): _SOURCE im '0 or 7
n "VIEW": VIEW (e(99) + 10, 10)-(50, 50): PSET (0, 0), 3: r POINT(0, 0): VIEW: CLS '3, drawn at (0, 0) or at (10, 10)
n "WINDOW": WINDOW (e(99), 0)-(1, 1): r PMAP(1, 0): WINDOW '1 or 319
n "VIEW PRINT": VIEW PRINT e(99) + 5 TO 9: r CSRLIN: VIEW PRINT '1 or 5
n "_FONT": _FONT e(99) + 8: r _FONT: _FONT 16 '16 or 8
n "_DEST": _DEST e(99) + im2: r (_DEST = im2): _DEST im '0 or -1
n "_SOURCE": _SOURCE e(99) + im2: r (_SOURCE = im2): _SOURCE im '0 or -1
n "_FREEIMAGE": _FREEIMAGE e(99) + t1: r _WIDTH(t1) '8 or error 258
n "_SAVEIMAGE": _SAVEIMAGE "error_skips.png", e(99) + im2: r _FILEEXISTS("error_skips.png") '0 or -1
SYSTEM
fail:
d = _DEST: _DEST _CONSOLE: PRINT " error"; ERR;: _DEST d: RESUME NEXT
SUB n (q$)
    d = _DEST: _DEST _CONSOLE: PRINT: PRINT q$; ":";: _DEST d
END SUB
SUB r (y)
    d = _DEST: _DEST _CONSOLE: PRINT y;: _DEST d
END SUB
SUB ts (y$)
    d = _DEST: _DEST _CONSOLE: PRINT " ["; y$; "]";: _DEST d
END SUB
