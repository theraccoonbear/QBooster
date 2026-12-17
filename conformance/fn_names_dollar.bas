' A function name without $ written with a $ is a string variable or array (TAB$, POS$, PEEK$, SHELL$), and a function name with $ written without it is a numeric one (MKDMBF, MKSMBF)
$CONSOLE:ONLY
TAB$(3) = "t"
PRINT "["; TAB$(3); "]["; TAB$(4); "]"
PRINT "["; POS$; "]["; PEEK$(0); "]["; SHELL$; "]"
CSRLIN$ = "c": PRINT CSRLIN$
MKDMBF = 2.5: PRINT MKDMBF; MKSMBF(1)
SYSTEM
