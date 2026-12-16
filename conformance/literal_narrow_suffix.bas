' Integer literals whose suffix is narrower than their value keep their full C++ value (int, or long above INT_MAX) and are converted to the suffix's type only where formatted: every operator, functions, stores, SELECT CASE, CONST
$CONSOLE:ONLY
DECLARE SUB showlong (a AS LONG)
DIM l AS LONG, q AS _INTEGER64, ui AS _UNSIGNED INTEGER, d AS DOUBLE, b AS _BYTE
DIM au(2) AS _UNSIGNED INTEGER, ab(2) AS _UNSIGNED _BYTE
PRINT "printed in the suffix's type"
PRINT 300%%; -300%%; 300~%%; -1~%%; 40000%; -40000%; 70000~%; -70000~%
PRINT 3000000000&; -3000000000&; 5000000000~&; -1~&; 5000000000%; 300~%
PRINT STR$(300%%); STR$(70000~%); STR$(5000000000&)
PRINT (70000~%); (300%%)
PRINT "arithmetic"
PRINT 300%% + 1; 300~%% - 1; 40000% * 2; 70000~% / 2; 70000~% \ 3; 70000~% MOD 65536
PRINT 5000000000~& + 1; 5000000000& - 1; 3000000000% * 2; 5000000000~& / 2; 5000000000& \ 2; 5000000000~& MOD 3000000000
PRINT 70000~% ^ 1; 300%% ^ 2; -300%% + 0; -70000~% * 1; -3000000000~& + 0
PRINT 2147483647% * 2; 2147483648% * 2; 2147483647~% + 1; 2147483648~% + 1; -2147483647%% * 2
PRINT "logical"
PRINT 70000~% AND &HFFFFF; 300%% OR 0; 70000~% XOR 0; 300~%% EQV 0; 300~%% IMP 0
PRINT NOT 70000~%; NOT 300%%; -(70000~%); -(300~%%); -(5000000000~&)
PRINT "comparisons"
PRINT 70000~% = 4464; 70000~% <> 70000; 70000~% < 65536; 70000~% > 65535; 300%% <= 127; 300%% >= 300
PRINT 5000000000~& > 4294967295; -300~%% < 0; -40000% = -40000; 3000000000& > 0
IF 65536~% THEN PRINT "true" ELSE PRINT "false"
IF 256%% AND 256 THEN PRINT "true" ELSE PRINT "false"
PRINT "128 at _BYTE"
PRINT 127%% * 2; 128%% * 2; -128%% * 2; -128%% - 1; -129%% - 1; 255~%% * 2; 256~%% * 2; -1~%% * 2
PRINT HEX$(-128%%); " "; HEX$(128%%); " "; HEX$(-129%%); " "; HEX$(-1~%%)
PRINT "functions"
PRINT HEX$(70000~%); " "; HEX$(-70000~%); " "; HEX$(300%%); " "; HEX$(-300%%); " "; HEX$(5000000000&); " "; HEX$(-1~%)
PRINT OCT$(70000~%); " "; OCT$(-70000~%); " "; OCT$(300~%%); " "; OCT$(5000000000~&)
PRINT ABS(70000~%); ABS(-300%%); ABS(5000000000~&); SGN(70000~%); SGN(-300~%%)
PRINT INT(70000~%); FIX(300%%); CINT(30000~%%); CLNG(70000~%); CSNG(70000~%); CDBL(5000000000~&)
PRINT SQR(70000~%); SIN(300%%); _SHL(70000~%, 1); _SHR(5000000000&, 1)
PRINT LEN(SPACE$(65538~%)); LEN(STRING$(258~%%, 65)); CVI(MKI$(70000~%)); CVL(MKL$(5000000000~&))
PRINT USING "###########"; 70000~%; 300%%; -300~%%; 5000000000~&; -1~%
PRINT "stores"
l = 70000~%: q = 5000000000~&: ui = 70000~%: d = 70000~%: b = 300~%%
PRINT l; q; ui; d; b
au(1) = 70000~%: ab(1) = 300%%: PRINT au(1); ab(1)
showlong 70000~%
showlong 300%%
FOR l = 65538~% TO 65539~%: PRINT l;: NEXT: PRINT
DIM a(65537~% TO 65538~%) AS INTEGER
PRINT LBOUND(a); UBOUND(a)
PRINT "SELECT CASE"
SELECT CASE 70000~%
    CASE 4464: PRINT "narrow"
    CASE 70000: PRINT "full"
END SELECT
SELECT CASE 40000%
    CASE -25536: PRINT "narrow"
    CASE 40000: PRINT "full"
END SELECT
SELECT CASE 5000000000&
    CASE 705032704: PRINT "narrow"
    CASE 5000000000: PRINT "full"
END SELECT
au(2) = 65535: ab(2) = 255
SELECT CASE au(2)
    CASE IS > -1: PRINT "signed"
    CASE ELSE: PRINT "unsigned"
END SELECT
SELECT CASE ab(2)
    CASE IS > -1: PRINT "signed"
    CASE ELSE: PRINT "unsigned"
END SELECT
ui = 65535
SELECT CASE ui
    CASE IS > -1: PRINT "signed"
    CASE ELSE: PRINT "unsigned"
END SELECT
SELECT CASE ui + 0
    CASE IS > -1: PRINT "signed"
    CASE ELSE: PRINT "unsigned"
END SELECT
PRINT "CONST"
CONST c1 = 70000~%, c2 = 300%%, c3 = 5000000000~&, c4 = 40000%, c5 = 3000000000&
PRINT c1; c2; c3; c4; c5; c1 / 2; c2 * 2; c3 + 1
CONST c6 = -1~%, c7 = -70000~%, c8 = -300%%, c9 = -(1~%), c10 = -1~&&, c11 = -(1~&&)
PRINT c6; c7; c8; c9; c10; c11; c6 + 0; c7 * 2
CONST c12% = 70000~%, c13~% = 70000, c14& = 5000000000~&, c15 = 70000~% + 1, c16 = 300%% * 2
PRINT c12%; c13~%; c14&; c15; c16
SYSTEM

SUB showlong (a AS LONG)
    PRINT a
END SUB
