' MKDMBF$ and CVDMBF (qbs_mk_cv.cpp: func_mkdmbf, func_cvdmbf): bytes of Microsoft Binary Format doubles, rounding of the mantissa, range, error 5
$CONSOLE:ONLY
DIM SHARED ec AS LONG
DIM s AS STRING, x AS DOUBLE, i AS LONG
ON ERROR GOTO h
DATA 0, 1, -1, 0.5, -0.5, 2, 100.25, 3.141592653589793, 1D10, -1D10, 1D-30, 1D30, 1D38, 1D100, 1D-100, 1D300, 1D-300, 0.1, 4503599627370496, 9007199254740992, 1D38
FOR i = 1 TO 21
    READ x
    mk x
    s = MKDMBF$(x)
    IF LEN(s) THEN PRINT "  back"; CVDMBF(s); (CVDMBF(s) = x)
NEXT

PRINT "argument types"
PRINT hx$(MKDMBF$(7)); hx$(MKDMBF$(7%)); hx$(MKDMBF$(7!)); hx$(MKDMBF$(1.1!)); hx$(MKDMBF$(-2.5##))
PRINT hx$(MKDMBF$(3000000000~&)); hx$(MKDMBF$(-123456789&&))
PRINT LEN(MKDMBF$(1))

PRINT "range and special values"
mk 1.7014118346046923D38
mk 1.7014118346046924D38
mk 2.9387358770557188D-39
mk 1D39
mk CVD(CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(240) + CHR$(127))
mk CVD(CHR$(1) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0))
mk CVD(CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(128))
mk CVD(CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(248) + CHR$(127))
mk CVD(CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0) + CHR$(240) + CHR$(255))

PRINT "CVDMBF of byte strings"
PRINT CVDMBF(STRING$(8, 0))
PRINT CVDMBF(CHR$(5) + CHR$(6) + CHR$(7) + CHR$(8) + CHR$(9) + CHR$(10) + CHR$(11) + CHR$(0))
PRINT CVDMBF(STRING$(7, 0) + CHR$(129))
PRINT CVDMBF(STRING$(6, 0) + CHR$(128) + CHR$(129))
PRINT CVDMBF(STRING$(7, 0) + CHR$(130))
PRINT CVDMBF(STRING$(7, 0) + CHR$(1))
PRINT CVDMBF(STRING$(7, 0) + CHR$(2))
PRINT CVDMBF(STRING$(7, 0) + CHR$(127))
PRINT CVDMBF(STRING$(7, 255))
PRINT CVDMBF(STRING$(8, 255))
PRINT CVDMBF(CHR$(255) + STRING$(5, 0) + CHR$(1) + CHR$(129))
PRINT CVDMBF(CHR$(1) + STRING$(5, 0) + CHR$(1) + CHR$(129))
PRINT CVDMBF(CHR$(1) + CHR$(2) + CHR$(3) + CHR$(4) + CHR$(5) + CHR$(6) + CHR$(7) + CHR$(8) + "extra")

PRINT "short strings"
cv ""
cv "abcdefg"
cv MKS$(1)
cv MKD$(1)
cv MKSMBF$(1)
cv MKDMBF$(1)
SYSTEM

SUB mk (v AS DOUBLE)
    ec = 0
    DIM t AS STRING
    t = MKDMBF$(v)
    PRINT v; hx$(t); "len"; LEN(t); "err"; ec
END SUB

SUB cv (t AS STRING)
    DIM y AS DOUBLE
    ec = 0
    y = -9
    y = CVDMBF(t)
    PRINT y; "err"; ec
END SUB

FUNCTION hx$ (t AS STRING)
    DIM r AS STRING, k AS LONG
    r = " "
    FOR k = 1 TO LEN(t)
        r = r + RIGHT$("0" + HEX$(ASC(t, k)), 2)
    NEXT
    IF LEN(t) = 0 THEN r = " empty"
    hx$ = r + " "
END FUNCTION

h:
ec = ERR
RESUME NEXT
