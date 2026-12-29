' The order in which qb64pe evaluates the operands of the graphics and screen statements when they read a file (docs/adr/1129-operand-evaluation-order.md)
$CONSOLE:ONLY
DEFLNG A-Z
ON ERROR GOTO fail
DIM a(400) AS _UNSIGNED LONG, ia(9) AS LONG
im = _NEWIMAGE(32, 32, 32): i2 = _NEWIMAGE(32, 32, 32): ip = _NEWIMAGE(32, 32, 256): ip2 = _NEWIMAGE(32, 32, 256): i13 = _NEWIMAGE(320, 200, 13): it = _NEWIMAGE(80, 25, 0)
ia(1) = im: ia(2) = i2: ia(4) = ip: ia(5) = ip2
_PALETTECOLOR 1, 77, ip2: _PALETTECOLOR 2, 99, ip2
_DEST i2: FOR y = 0 TO 31: FOR x = 0 TO 31: PSET (x, y), _RGB32(x * 8, y * 8, x * y): NEXT: NEXT
_DEST im: _SOURCE im
nx "531": PSET (VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))), _RGB32(VAL(INPUT$(1, #9)) * 20, 99, 50): pic "pset"
nx "531": PRESET (VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))), _RGB32(VAL(INPUT$(1, #9)) * 20, 99, 50): pic "preset"
nx "12942": LINE (VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)))-(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))), _RGB32(VAL(INPUT$(1, #9)) * 20, 99, 50): pic "line"
nx "612942": LINE (VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)))-(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))), _RGB32(VAL(INPUT$(1, #9)) * 20, 99, 50), B, VAL(INPUT$(1, #9)) * 1111: pic "linestyle"
nx "531": LINE -(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))), _RGB32(VAL(INPUT$(1, #9)) * 20, 99, 50): pic "line2"
nx "9123546": CIRCLE (VAL(INPUT$(1, #9)) + 8, VAL(INPUT$(1, #9)) + 8), VAL(INPUT$(1, #9)) + 3, _RGB32(VAL(INPUT$(1, #9)) * 20, 99, 50), VAL(INPUT$(1, #9)) / 4, VAL(INPUT$(1, #9)) / 2, VAL(INPUT$(1, #9)) / 9: pic "circle"
nx "3528": LINE (0, 5)-(31, 5), &HFFFFFFFF: PAINT (VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))), _RGB32(VAL(INPUT$(1, #9)) * 20, 99, 50), _RGB32(255, 255, 250 + VAL(INPUT$(1, #9))): pic "paint"
nx "abcd28": LINE (0, 5)-(31, 5), &HFFFFFFFF: PAINT (VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))), INPUT$(4, #9), &HFFFFFFFF: pic "painttile"
nx "25": COLOR _RGB32(VAL(INPUT$(1, #9)) * 20, 99, 50), _RGB32(VAL(INPUT$(1, #9)) * 20, 99, 50): l _DEFAULTCOLOR: l _BACKGROUNDCOLOR
nx "x47": _PRINTSTRING (VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))), INPUT$(1, #9): pic "printstring"
nx "9812": _PUTIMAGE (VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)))-(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))), i2: pic "putimage"
nx "56219812": _PUTIMAGE (VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)))-(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))), i2, im, (VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)))-(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))): pic "putimage8"
nx "12": _PUTIMAGE , ia(VAL(INPUT$(1, #9))), ia(VAL(INPUT$(1, #9))): pic "putimages"
nx "649812": VIEW (VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)))-(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))), _RGB32(VAL(INPUT$(1, #9)) * 20, 99, 50), _RGB32(VAL(INPUT$(1, #9)) * 20, 99, 50): VIEW: pic "view"
nx "9812": WINDOW (VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)))-(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))): l PMAP(0, 0): l PMAP(0, 1): l PMAP(31, 0): l PMAP(31, 1): WINDOW
nx "52": LINE (0, 5)-(31, 5), &HFFFFFFFF: CLS VAL(INPUT$(1, #9)), _RGB32(VAL(INPUT$(1, #9)) * 20, 99, 50): pic "cls"
_SOURCE i2: nx "779812": GET (VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)))-(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))), a(VAL(INPUT$(1, #9))): _SOURCE im: FOR i = 0 TO 20: l a(i): NEXT
nx "27734": PUT (VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))), a(VAL(INPUT$(1, #9))), _CLIP PSET, VAL(INPUT$(1, #9)): pic "put"
nx "35": _DEST i13: PALETTE VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)) * 257: FOR i = 0 TO 9: l _PALETTECOLOR(i, i13): NEXT
nx "54": _COPYPALETTE ia(VAL(INPUT$(1, #9))), ia(VAL(INPUT$(1, #9))): FOR i = 0 TO 5: l _PALETTECOLOR(i, ip): l _PALETTECOLOR(i, ip2): NEXT
nx "35": _MAPUNICODE VAL(INPUT$(1, #9)) + 300 TO VAL(INPUT$(1, #9)) + 60: FOR i = 60 TO 69: l _MAPUNICODE(i): NEXT
nx "1235": _DEST it: LOCATE VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)), 0, VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)): l CSRLIN: l POS(0)
nx "235": COLOR VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)): l _DEFAULTCOLOR: l _BACKGROUNDCOLOR
nx "82": VIEW PRINT VAL(INPUT$(1, #9)) TO VAL(INPUT$(1, #9)): l CSRLIN: VIEW PRINT
nx "58": WIDTH VAL(INPUT$(1, #9)) * 10, VAL(INPUT$(1, #9)) * 10: l _WIDTH: l _HEIGHT
nx "21": SCREEN 7, , VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)): PSET (3, 3), 5: PCOPY 1, 0: SCREEN , , 0, 0: l POINT(3, 3)
CLOSE
SYSTEM
fail:
_DEST _CONSOLE: PRINT " error"; ERR;: _DEST im: RESUME NEXT
SUB nx (d$)
    d = _DEST: _DEST _CONSOLE: PRINT: PRINT d$; ":";: _DEST d
    CLOSE #9
    OPEN "stmt_order_n" FOR OUTPUT AS #9: PRINT #9, d$;: CLOSE #9
    OPEN "stmt_order_n" FOR INPUT AS #9
END SUB
SUB l (n)
    d = _DEST: _DEST _CONSOLE: PRINT n;: _DEST d
END SUB
SUB pic (n$)
    SHARED im AS LONG
    h = 7
    FOR y = 0 TO 31: FOR x = 0 TO 31
            h = (h * 31 + (POINT(x, y) AND &HFFFFFF)) AND &HFFFFFF
    NEXT: NEXT
    _DEST im: LINE (0, 0)-(31, 31), &HFF000000, BF: PSET (0, 0), &HFF000000
    COLOR &HFFFFFFFF, &HFF000000
    _DEST _CONSOLE: PRINT n$; h;: _DEST im
END SUB
