' The screen of sub_end on SCREEN 0, done by hand with libqb's steps (_DEST _DISPLAY, VIEW PRINT on the last row, PRINT, the prompt without a newline), since nothing can read the screen after END; scripts/end-wait-test.sh checks that END leaves the same cells (docs/adr/1628-*.md)
' window
DIM f AS INTEGER, r AS INTEGER, c AS INTEGER, s AS STRING
f = FREEFILE
OPEN "/dev/stdout" FOR APPEND AS #f
COLOR 14, 1
PRINT "line one"
PRINT "line two"
LOCATE 25, 1
PRINT "last row";
_DEST _DISPLAY
VIEW PRINT 25 TO 25
PRINT
PRINT "Press any key to continue";
FOR r = 1 TO 25
    s = ""
    FOR c = 1 TO 80
        s = s + CHR$(SCREEN(r, c))
    NEXT c
    PRINT #f, RTRIM$(s)
NEXT r
PRINT #f, "attr"; SCREEN(25, 1, 1); SCREEN(25, 30, 1)
SYSTEM
