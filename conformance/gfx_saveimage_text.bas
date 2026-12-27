' _SAVEIMAGE of a text page (SCREEN 0, 80x25): every character 0 to 255 in cells whose colours run through the 16 foregrounds, the blinking ones (17 to 31, which libqb's saveimage draws with a bright background), and the 8 backgrounds; the file's length and CRC-32 (libqb renders the cells with its 8x16 font to a 640x400 image)
$CONSOLE:ONLY
DIM r AS LONG, c AS LONG
_DEST 0
_CONTROLCHR OFF
FOR r = 1 TO 25
    FOR c = 1 TO 80
        COLOR (r * 7 + c) AND 31, (r + c * 3) AND 7
        LOCATE r, c
        PRINT CHR$(((r - 1) * 80 + c - 1) AND 255);
    NEXT c
NEXT r
COLOR 7, 0
_DEST _CONSOLE
Gone "st_default.png"
Gone "st_page0.png"
Gone "st_console.png"
_SAVEIMAGE "st_default.png"
FileInfo "st_default.png"
_SAVEIMAGE "st_page0.png", 0
FileInfo "st_page0.png"
_SAVEIMAGE "st_console.png", _CONSOLE
FileInfo "st_console.png"
Gone "st_default.png"
Gone "st_page0.png"
Gone "st_console.png"
SYSTEM

SUB Gone (fname AS STRING)
    IF _FILEEXISTS(fname) THEN KILL fname
END SUB

SUB FileInfo (fname AS STRING)
    DIM s AS STRING
    s = _READFILE$(fname)
    PRINT fname; ": bytes"; LEN(s); "crc "; HEX$(_CRC32(s)); " "; MID$(s, 2, 3)
END SUB
