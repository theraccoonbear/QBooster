' operations on a STRING * n parameter: MID$ assignment, LSET, RSET, SWAP, concatenation, ASC, LEFT$/RIGHT$, INSTR, the a$ spelling of the same name
$CONSOLE:ONLY
DIM x AS STRING * 6, y AS STRING * 6
x = "abcdef"
y = "uvwxyz"
ops x, y
PRINT "["; x; "]["; y; "]"
ops "q", "r"
SYSTEM

SUB ops (a AS STRING * 3, b AS STRING * 3)
    PRINT "["; a; "]["; b; "]"; LEN(a); LEN(b)
    MID$(a, 2, 1) = "#"
    PRINT "["; a; "]"
    LSET b = "L"
    PRINT "["; b; "]"
    RSET b = "R"
    PRINT "["; b; "]"
    SWAP a, b
    PRINT "["; a; "]["; b; "]"
    a = a + "tail"
    PRINT "["; a; "]"; LEN(a)
    PRINT ASC(a); LEFT$(a, 2); RIGHT$(a, 2); INSTR(a, "t")
    a$ = "dollar"
    PRINT "["; a; "]["; a$; "]"; LEN(a$)
END SUB
