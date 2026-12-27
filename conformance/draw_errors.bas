' DRAW bad commands and number forms: each string run on a fresh image from (4, 3), showing the error raised (5, 6 or none) and what was drawn before it; signs, decimal points, spaces and separators in numbers; colours and sizes out of range; a text destination
$CONSOLE:ONLY
DIM SHARED img AS LONG, red AS _UNSIGNED LONG, green AS _UNSIGNED LONG, blue AS _UNSIGNED LONG, white AS _UNSIGNED LONG

SUB Dump (title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, p AS _UNSIGNED LONG
    _SOURCE img
    FOR y = 0 TO _HEIGHT(img) - 1
        s = ""
        FOR x = 0 TO _WIDTH(img) - 1
            p = POINT(x, y)
            IF p = 0 THEN
                s = s + "."
            ELSEIF p = white THEN
                s = s + "#"
            ELSEIF p = red THEN
                s = s + "r"
            ELSEIF p = green THEN
                s = s + "g"
            ELSEIF p = blue THEN
                s = s + "b"
            ELSE
                s = s + "?"
            END IF
        NEXT x
        PRINT title; y; " "; s
    NEXT y
    _SOURCE _CONSOLE
END SUB

red = _RGB32(255, 0, 0)
green = _RGB32(0, 255, 0)
blue = _RGB32(0, 0, 255)
white = _RGB32(255, 255, 255)
DIM SHARED errn AS INTEGER
ON ERROR GOTO handler
Try "R3"
Try "Z"
Try "R3 Q"
Try "M"
Try "M5"
Try "M5,"
Try "M5,x"
Try "M,5"
Try "M x,5"
Try "M5 6"
Try "M+"
Try "M+5,"
Try "M5;6"
Try "T"
Try "TB5"
Try "T A5"
Try "TA"
Try "TA x"
Try "TA R3"
Try "C"
Try "Cx"
Try "C1.5"
Try "C-"
Try "S"
Try "S-4"
Try "S-0"
Try "Sx"
Try "A"
Try "A4"
Try "A-1"
Try "A1.5"
Try "A 3"
Try "P"
Try "P3"
Try "P3,"
Try "P3 4"
Try "P1.5,2"
Try "P3,x"
Try "P,3"
Try "R-"
Try "R+"
Try "R."
Try "R..5"
Try "R5.5.5"
Try "R1e3"
Try "R5-3"
Try "R5+3"
Try "R 5 5"
Try "R- 5"
Try "R-+5"
Try "R+-5"
Try "R--5"
Try "R0.0"
Try "R.5"
Try "U-3 D-3"
Try "L2 X"
Try "X"
Try "B"
Try "N"
Try "BN"
Try "NB"
Try "R5 ; ; ; U3"
Try "R5;;U3"
Try "R5,U3"
Try "R5 , U3"
Try "R3 !"
Try "R3 @"
Try "R3 %"
Try "R3 &"
Try "R3 $"
Try "R3 #"
Try "E"
Try "F"
Try "G"
Try "H"
Try "e-1"
Try "f.5"
Try "R99999999999"
Try "D3.9"
Try "U3.5"
Try "R2147483648"
Try "R-2147483649"
Try "R9999999999999999999999"
Try "C999999999999"
Try "C4294967296"
Try "C-4294967297"
Try "P1,2 R2"
Try "R2 P1"
Try "P3,4,5"
Text
PRINT "done"
SYSTEM

handler:
errn = ERR
RESUME NEXT

SUB Try (f AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, o AS STRING, p AS _UNSIGNED LONG, old AS LONG
    old = img
    img = _NEWIMAGE(16, 8, 32)
    _DEST img
    CLS , 0
    PSET (4, 3)
    errn = 0
    DRAW f
    PSET STEP(0, 0), red
    o = ""
    _SOURCE img
    FOR y = 0 TO 7
        s = ""
        FOR x = 0 TO 15
            p = POINT(x, y)
            IF p = 0 THEN
                s = s + "."
            ELSEIF p = red THEN
                s = s + "r"
            ELSE
                s = s + "#"
            END IF
        NEXT x
        IF INSTR(s, "#") + INSTR(s, "r") > 0 THEN o = o + s + "/"
    NEXT y
    _SOURCE _CONSOLE
    _DEST _CONSOLE
    PRINT "["; f; "] error"; errn; " "; o
    IF old <> 0 THEN _FREEIMAGE old
END SUB

SUB Text
    DIM s AS LONG
    s = _DEST
    _DEST _CONSOLE
    errn = 0
    DRAW "R3"
    PRINT "console error"; errn
    errn = 0
    DRAW ""
    PRINT "console empty error"; errn
    _DEST s
END SUB
