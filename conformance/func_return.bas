' FUNCTION results: name assignment with and without suffix, unassigned results, EXIT FUNCTION, no parameter list, recursion, string temporaries across calls
$CONSOLE:ONLY
PRINT Twice%(21)
PRINT Half(3)
PRINT Half!(3)
PRINT Greet$("Bob")
PRINT Nothing%(1); "["; NothingS$(1); "]"
PRINT Early&(1); Early&(-1)
PRINT Seven; Seven + 1; Seven%
PRINT Fact#(10)
PRINT "a" + Greet$("x" + "y") + "b" + Greet$(Greet$("z")) + "c"
x = Twice%(Twice%(2)) + Twice%(1)
PRINT x
PRINT LEN(Greet$("abc"))
PRINT Dbl#(1) / 3
PRINT Lng&(7) / 2
SYSTEM

FUNCTION Twice% (n AS INTEGER)
    Twice% = n * 2
END FUNCTION

FUNCTION Half (n AS INTEGER)
    Half = n / 2
END FUNCTION

FUNCTION Greet$ (who AS STRING)
    DIM tmp AS STRING
    tmp = "hi " + who
    Greet$ = "<" + tmp + ">"
END FUNCTION

FUNCTION Nothing% (n AS INTEGER)
    n = n
END FUNCTION

FUNCTION NothingS$ (n AS INTEGER)
    n = n
END FUNCTION

FUNCTION Early& (n AS INTEGER)
    Early& = 5
    IF n < 0 THEN EXIT FUNCTION
    Early& = 6
END FUNCTION

FUNCTION Seven%
    Seven% = 7
END FUNCTION

FUNCTION Fact# (n AS INTEGER)
    IF n <= 1 THEN
        Fact# = 1
    ELSE
        Fact# = n * Fact#(n - 1)
    END IF
END FUNCTION

FUNCTION Dbl# (n AS INTEGER)
    Dbl# = n
END FUNCTION

FUNCTION Lng& (n AS INTEGER)
    Lng& = n
END FUNCTION
