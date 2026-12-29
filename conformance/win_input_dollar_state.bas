' INPUT$(n) from the keyboard on graphics images, shown and not shown, with _DISPLAY in use, before and after INPUT; the pixels, _DEST and the display state stay as they were; _KEYHIT still has its keys; input typed into the window (docs/adr/1599-*.md)
' window
$CONSOLE
'> wait ready
'> tap a
'> tap b
'> tap c
'> tap d
'> tap e
'> tap f
'> tap g
'> tap h
'> tap Return
'> tap i
'> tap j
'> wait hit
'> tap k
DIM SHARED s AS STRING
DIM a AS STRING, i AS LONG, k AS LONG
SCREEN 13
PAINT (10, 10), 4
LOCATE 2, 3
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
a = INPUT$(1)
State "13", a
SCREEN _NEWIMAGE(64, 48, 32)
i = _NEWIMAGE(50, 40, 32)
_DEST i
a = INPUT$(1)
State "hidden" + STR$(_DEST = i), a
_DEST 0
_DISPLAY
PRINT "x"
a = INPUT$(1)
State "display", a
_AUTODISPLAY
a = INPUT$(2)
State "auto", a
SCREEN 0
a = INPUT$(1)
INPUT ; a
State "input", a
a = INPUT$(2)
State "after", a
_KEYCLEAR
OPEN "hit" FOR OUTPUT AS #1: CLOSE #1
a = INPUT$(1)
DO: k = _KEYHIT: LOOP UNTIL k > 0
State "keyhit" + STR$(k), a
_DEST _CONSOLE
PRINT s
SYSTEM

SUB State (what AS STRING, t AS STRING)
    DIM x AS LONG, y AS LONG, n AS LONG
    IF _PIXELSIZE(0) THEN
        _SOURCE 0
        FOR y = 0 TO _HEIGHT(0) - 1
            FOR x = 0 TO _WIDTH(0) - 1
                n = n + (POINT(x, y) AND 255)
            NEXT
        NEXT
    END IF
    s = s + what + " [" + t + "] at" + STR$(CSRLIN) + STR$(POS(0)) + " auto" + STR$(_AUTODISPLAY) + " sum" + STR$(n) + CHR$(10)
END SUB
