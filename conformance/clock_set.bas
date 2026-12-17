' DATE$ = and TIME$ = are statements (sub_date, sub_time: stubs in libqb, so the clock is never set); DATE$ and TIME$ stay the functions
$CONSOLE:ONLY
DATE$ = "01-01-2000"
TIME$ = "12:00:00"
PRINT LEN(DATE$); LEN(TIME$)
PRINT MID$(DATE$, 3, 1); MID$(DATE$, 6, 1); MID$(TIME$, 3, 1); MID$(TIME$, 6, 1)
date$ = "x": time$ = "y": PRINT "colon"
IF 1 THEN DATE$ = "x" ELSE TIME$ = "y"
PRINT "if"
x$ = "1-1-2000"
DATE$ = x$ + ""
TIME$ = ("12" + ":00")
PRINT x$
DIM a AS STRING * 3
a = "abc"
DATE$ = a
TIME$ = a
PRINT a
DATE$ = f$
TIME$ = f$
s
DATE = 1: TIME = 2: DATE% = 3: TIME% = 4
PRINT DATE; TIME; DATE%; TIME%
PRINT LEN(DATE$); LEN(TIME$)
SYSTEM

FUNCTION f$
    PRINT "f called"
    f$ = "x"
END FUNCTION

SUB s
    DATE$ = "x"
    TIME$ = "y"
    PRINT LEN(DATE$); LEN(TIME$)
END SUB
