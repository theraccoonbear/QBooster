' _PUTIMAGE with the same image as source and destination: a SCREEN page given by number is copied onto itself (plain and stretched, palette and 32-bit screens); an image handle names the SCREEN page of that number instead (made if missing, the image unchanged); without handles the copy is of page 0
$CONSOLE:ONLY
SCREEN 13
FOR y = 0 TO 3: FOR x = 0 TO 3: PSET (x, y), 1 + x + y * 4: NEXT: NEXT
_PUTIMAGE (4, 0), 0, 0
_PUTIMAGE (0, 4)-(7, 11), 0, 0, (0, 0)-(3, 3)
_PUTIMAGE (8, 0)-(11, 3), 0, 0, (3, 0)-(0, 3)
img& = _NEWIMAGE(8, 8, 13)
_DEST img&
FOR y = 0 TO 3: FOR x = 0 TO 3: PSET (x, y), 100 + x + y * 4: NEXT: NEXT
_SOURCE img&
_PUTIMAGE (4, 4)
_PUTIMAGE (2, 2), img&, img&
_DEST _CONSOLE
show 0, 12, 12
show img&, 8, 8
n& = _NEWIMAGE(2, 2, 13)
PRINT "next handle"; n&
SCREEN 7
PSET (0, 0), 9: PSET (1, 0), 12
_PUTIMAGE (2, 0), 0, 0
_DEST _CONSOLE
show 0, 4, 1
s& = _NEWIMAGE(6, 2, 32)
SCREEN s&
PSET (0, 0), &HFF112233: PSET (1, 1), &H80FFFFFF
_PUTIMAGE (2, 0), s&, s&
_PUTIMAGE (3, 0), 0, 0
_DEST _CONSOLE
show s&, 6, 2
SYSTEM

SUB show (h&, w, ht)
    s& = _SOURCE
    _SOURCE h&
    FOR y = 0 TO ht - 1
        FOR x = 0 TO w - 1: PRINT " "; HEX$(POINT(x, y));: NEXT
        PRINT
    NEXT
    _SOURCE s&
END SUB
