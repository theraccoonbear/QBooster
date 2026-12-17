' names qb64pe accepts beside builtins: a numeric builtin's name with $, the stem of a $ builtin with any suffix, names with two leading underscores
$CONSOLE:ONLY
ERR$ = "a"
SIN$ = "b"
DIM LBOUND$
LBOUND$ = "c"
DIM TIMER$
TIMER$ = "d"
PRINT ERR$; SIN$; LBOUND$; TIMER$
LEFT = 1
DIM CHR
CHR = 2
LEFT% = 3
CHR& = 4
MID# = 5
PRINT LEFT; CHR; LEFT%; CHR&; MID#
CONST __FOO = 6
PRINT __FOO
t 7
PRINT ERR; LEN("ab"); ASC("A")
SYSTEM

SUB t (__BAR)
    PRINT __BAR
END SUB
