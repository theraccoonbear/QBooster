' Keyboard INPUT into an array element whose subscripts read a file: the order of evaluation (docs/adr/1822-element-address-last.md)
'< 11,22
'< 33
'< 44,55
'< 66
$CONSOLE:ONLY
DEFLNG A-Z
TYPE t
    n AS LONG
    w(9) AS LONG
END TYPE
DIM SHARED a(9), g(9, 9), r(9) AS t, s(9) AS STRING
OPEN "elem_ref_input_state.txt" FOR OUTPUT AS #9: PRINT #9, "35472345618": CLOSE #9
OPEN "elem_ref_input_state.txt" FOR INPUT AS #9
INPUT a(VAL(INPUT$(1, #9))), a(VAL(INPUT$(1, #9))): CALL show
INPUT r(VAL(INPUT$(1, #9))).w(VAL(INPUT$(1, #9))): CALL show
INPUT s(VAL(INPUT$(1, #9))), g(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))): CALL show
INPUT "q", a(VAL(INPUT$(1, #9))): CALL show
SYSTEM
SUB show
    FOR i = 0 TO 9
        IF a(i) THEN PRINT " a"; i; a(i);
        IF LEN(s(i)) THEN PRINT " s"; i; s(i);
        FOR j = 0 TO 9
            IF g(i, j) THEN PRINT " g"; i; j; g(i, j);
            IF r(i).w(j) THEN PRINT " w"; i; j; r(i).w(j);
        NEXT
    NEXT
    PRINT
END SUB
