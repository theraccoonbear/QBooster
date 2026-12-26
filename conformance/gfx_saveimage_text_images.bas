' _SAVEIMAGE of text images made by _NEWIMAGE(w, h, 0) at several sizes and in every font (libqb draws a cell 8 pixels wide and 8, 14 or 16 high, 16 for the 40-column fonts too), the file's length and CRC-32; the same image's saved size follows its cells, and an untouched image is blank cells in attribute 7
$CONSOLE:ONLY
DIM k AS LONG, s AS LONG, img AS LONG, fonts(5) AS LONG, wd(4) AS LONG, ht(4) AS LONG
fonts(0) = 8: fonts(1) = 14: fonts(2) = 16: fonts(3) = 9: fonts(4) = 15: fonts(5) = 17
wd(0) = 1: ht(0) = 1
wd(1) = 7: ht(1) = 3
wd(2) = 40: ht(2) = 25
wd(3) = 80: ht(3) = 25
wd(4) = 100: ht(4) = 20
FOR s = 0 TO 4
    FOR k = 0 TO 5
        img = _NEWIMAGE(wd(s), ht(s), 0)
        _FONT fonts(k), img
        Fill img
        Save img, "sti" + LTRIM$(STR$(wd(s))) + "_" + LTRIM$(STR$(fonts(k))) + ".png"
        _FREEIMAGE img
    NEXT k
NEXT s
img = _NEWIMAGE(5, 2, 0)
Save img, "sti_blank.png"
_FREEIMAGE img
SYSTEM

SUB Fill (img AS LONG)
    DIM r AS LONG, c AS LONG
    _DEST img
    _CONTROLCHR OFF
    FOR r = 1 TO _HEIGHT(img)
        FOR c = 1 TO _WIDTH(img)
            COLOR (r * 3 + c) AND 31, (r + c) AND 7
            LOCATE r, c
            PRINT CHR$((r * 31 + c * 7) AND 255);
        NEXT c
    NEXT r
    _DEST _CONSOLE
END SUB

SUB Save (img AS LONG, fname AS STRING)
    DIM s AS STRING
    IF _FILEEXISTS(fname) THEN KILL fname
    _SAVEIMAGE fname, img
    s = _READFILE$(fname)
    PRINT fname; ": bytes"; LEN(s); "crc "; HEX$(_CRC32(s))
    KILL fname
END SUB
