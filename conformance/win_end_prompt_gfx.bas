' The screen of sub_end on a 32-bit graphics screen, done by hand with libqb's steps (_DEST _DISPLAY, VIEW PRINT on the last row of the font, PRINT, the prompt without a newline), each row of 16 pixel rows reported as the CRC-32 of its pixels; scripts/end-wait-test.sh checks that END leaves the same pixels (docs/adr/1628-*.md)
' window
DIM f AS INTEGER, r AS INTEGER, x AS INTEGER, y AS INTEGER, s AS STRING
f = FREEFILE
OPEN "/dev/stdout" FOR APPEND AS #f
SCREEN _NEWIMAGE(640, 400, 32)
COLOR _RGB32(255, 255, 0), _RGB32(0, 0, 128)
PRINT "line one"
PRINT "line two"
LOCATE 25, 1
PRINT "last row";
_DEST _DISPLAY
VIEW PRINT 25 TO 25
PRINT
PRINT "Press any key to continue";
_SOURCE _DISPLAY
FOR r = 1 TO 25
    s = ""
    FOR y = (r - 1) * 16 TO r * 16 - 1
        FOR x = 0 TO 639
            s = s + MKL$(POINT(x, y))
        NEXT x
    NEXT y
    PRINT #f, r; HEX$(_CRC32(s))
NEXT r
SYSTEM
