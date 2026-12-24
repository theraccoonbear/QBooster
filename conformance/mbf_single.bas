' MKSMBF$ and CVSMBF (qbs_mk_cv.cpp: func_mksmbf, func_cvsmbf): bytes of Microsoft Binary Format singles, round trips, exponent edge cases, error 5
$CONSOLE:ONLY
DIM SHARED ec AS LONG
DIM s AS STRING, x AS SINGLE, i AS LONG
ON ERROR GOTO h
DATA 0, 1, -1, 0.5, -0.5, 2, 100.25, 3.14159, 1E10, -1E10, 1E-30, 1E30, 1E38, -1E38, 16777216, 0.1, 1.5E-38, 1.2E-38
FOR i = 1 TO 18
    READ x
    s = MKSMBF$(x)
    PRINT x; hx$(s); " ->"; CVSMBF(s); (CVSMBF(s) = x)
NEXT

PRINT "argument types"
PRINT hx$(MKSMBF$(7)); hx$(MKSMBF$(7%)); hx$(MKSMBF$(7&)); hx$(MKSMBF$(7#)); hx$(MKSMBF$(1.1#)); hx$(MKSMBF$(-2.5##))
PRINT hx$(MKSMBF$(3000000000~&)); hx$(MKSMBF$(-123456789&&))
PRINT LEN(MKSMBF$(1))

PRINT "overflow and special values"
mk 3.4E38
mk -3.4E38
mk 1.7014117E38
mk CVS(CHR$(0) + CHR$(0) + CHR$(128) + CHR$(127))
mk CVS(CHR$(1) + CHR$(0) + CHR$(0) + CHR$(0))
mk CVS(CHR$(0) + CHR$(0) + CHR$(0) + CHR$(128))
mk CVS(CHR$(1) + CHR$(0) + CHR$(0) + CHR$(255))
mk CVS(CHR$(0) + CHR$(0) + CHR$(192) + CHR$(127))

PRINT "CVSMBF of byte strings"
PRINT CVSMBF(CHR$(0) + CHR$(0) + CHR$(0) + CHR$(0))
PRINT CVSMBF(CHR$(5) + CHR$(6) + CHR$(7) + CHR$(0))
PRINT CVSMBF(CHR$(0) + CHR$(0) + CHR$(0) + CHR$(129))
PRINT CVSMBF(CHR$(0) + CHR$(0) + CHR$(128) + CHR$(129))
PRINT CVSMBF(CHR$(0) + CHR$(0) + CHR$(0) + CHR$(130))
PRINT CVSMBF(CHR$(0) + CHR$(0) + CHR$(0) + CHR$(1))
PRINT CVSMBF(CHR$(0) + CHR$(0) + CHR$(0) + CHR$(2))
PRINT CVSMBF(CHR$(0) + CHR$(0) + CHR$(0) + CHR$(3))
PRINT CVSMBF(CHR$(255) + CHR$(255) + CHR$(127) + CHR$(255))
PRINT CVSMBF(CHR$(255) + CHR$(255) + CHR$(255) + CHR$(255))
PRINT CVSMBF(CHR$(1) + CHR$(2) + CHR$(3) + CHR$(4) + "extra")
PRINT hx$(MKSMBF$(CVSMBF(CHR$(0) + CHR$(0) + CHR$(0) + CHR$(1))))

PRINT "short strings"
cv ""
cv "abc"
cv MKI$(1)
cv MKS$(1)
SYSTEM

SUB mk (v AS SINGLE)
    ec = 0
    DIM t AS STRING
    t = MKSMBF$(v)
    PRINT hx$(t); "len"; LEN(t); "err"; ec
END SUB

SUB cv (t AS STRING)
    DIM y AS SINGLE
    ec = 0
    y = -9
    y = CVSMBF(t)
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
