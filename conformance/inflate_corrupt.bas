' _INFLATE$ on input that is not a complete zlib stream (compression.cpp: the result of a failed uncompress is the buffer as far as it was filled): without a size a 10 MB buffer, with one a buffer of that size
$CONSOLE:ONLY
DIM good AS STRING, z AS STRING
good = unhex$("7801CB48CDC9C957C8C04196E717E5A40000EBCF0D2D")

PRINT "without a size"
probe "empty", ""
probe "one byte", "x"
probe "text", "hello world"
probe "bad header", MID$(good, 1, 1) + CHR$(&H9D) + MID$(good, 3)
probe "header only", LEFT$(good, 2)
probe "bad compression method", CHR$(&H79) + MID$(good, 2)
probe "truncated in the data", LEFT$(good, 10)
probe "truncated before the checksum", LEFT$(good, LEN(good) - 4)
probe "truncated in the checksum", LEFT$(good, LEN(good) - 2)
z = good
MID$(z, LEN(z), 1) = CHR$(0)
probe "wrong checksum", z
z = good
MID$(z, 3, 1) = CHR$(7)
probe "block type 3", z
z = CHR$(&H78) + CHR$(1) + CHR$(1) + CHR$(5) + CHR$(0) + CHR$(0) + CHR$(0) + "hello" + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0)
probe "stored block, bad length check", z
z = CHR$(&H78) + CHR$(1) + CHR$(1) + CHR$(5) + CHR$(0) + CHR$(&HFA) + CHR$(&HFF) + "hel"
probe "stored block, cut short", z
z = CHR$(&H78) + CHR$(1) + CHR$(1) + CHR$(5) + CHR$(0) + CHR$(&HFA) + CHR$(&HFF) + "hello" + be$(_ADLER32("hello"))
probe "stored block, valid", z
z = CHR$(&H78) + CHR$(1) + CHR$(1) + CHR$(5) + CHR$(0) + CHR$(&HFA) + CHR$(&HFF) + "hello" + be$(_ADLER32("hellp"))
probe "stored block, wrong checksum", z
z = CHR$(&H78) + CHR$(1) + CHR$(0) + CHR$(5) + CHR$(0) + CHR$(&HFA) + CHR$(&HFF) + "hello"
probe "stored block, not final, cut short", z
z = unhex$("78019D945952C3301044AFA203E4032DD6529C86C540C0C410084B4E9F99E9F6")
probe "dynamic block, cut short", z

PRINT "with a size"
probes "empty", "", 10
probes "text", "hello world", 10
probes "bad header", MID$(good, 1, 1) + CHR$(&H9D) + MID$(good, 3), 10
probes "truncated in the data", LEFT$(good, 10), 40
probes "truncated before the checksum", LEFT$(good, LEN(good) - 4), 40
z = good
MID$(z, LEN(z), 1) = CHR$(0)
probes "wrong checksum", z, 40
probes "wrong checksum, exact size", z, 35
probes "wrong checksum, short size", z, 20
probes "valid, short size", good, 20
probes "valid, long size", good, 50
probes "valid, size 1", good, 1
SYSTEM

SUB probe (label AS STRING, z AS STRING)
    DIM r AS STRING
    r = _INFLATE$(z)
    show label, r
END SUB

SUB probes (label AS STRING, z AS STRING, n AS _INTEGER64)
    DIM r AS STRING
    r = _INFLATE$(z, n)
    show label, r
END SUB

SUB show (label AS STRING, r AS STRING)
    DIM p AS LONG
    p = INSTR(r, CHR$(0))
    IF p = 0 THEN p = LEN(r) + 1
    PRINT label; ": len"; LEN(r); "first NUL at"; p; "["; LEFT$(r, p - 1); "]"; "rest is NULs:";
    PRINT (MID$(r, p) = STRING$(LEN(r) - p + 1, 0))
END SUB

FUNCTION unhex$ (h AS STRING)
    DIM r AS STRING, k AS LONG
    FOR k = 1 TO LEN(h) STEP 2
        r = r + CHR$(VAL("&H" + MID$(h, k, 2)))
    NEXT
    unhex$ = r
END FUNCTION

FUNCTION be$ (v AS _UNSIGNED LONG)
    be$ = CHR$((v \ 16777216) AND 255) + CHR$((v \ 65536) AND 255) + CHR$((v \ 256) AND 255) + CHR$(v AND 255)
END FUNCTION
