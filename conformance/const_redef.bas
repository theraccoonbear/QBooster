' CONST redefined in the same scope with an equal value is accepted and the first definition stays; the value comparison is by the new constant's kind
$CONSOLE:ONLY
'$INCLUDE:'include/const_redef.bi'
CONST INC_KEY = 32
CONST inc_key = 32
CONST INC_NAME$ = "inc"
CONST INC_RATIO = 0.25
CONST INC_RATIO = 1 / 4
'$INCLUDE:'include/const_redef.bi'

CONST A = 5
CONST A = 5
CONST a = 5
CONST A% = 5
CONST A& = 5
CONST A&& = 5
CONST A = 2 * 3 - 1
CONST A = 5.0
CONST A = 10 / 2
CONST A = 5.0#
PRINT A; A * 1000000000
CONST A = 5, A = 5

CONST F = 0.1
CONST F = 0.1
CONST F = 0.1#
CONST F! = 0.1
CONST F# = 0.1
PRINT F; F * 3

CONST H = 5.5
CONST H = 5.5#
CONST H! = 5.5
CONST H# = 5.5
CONST H = 11 / 2
PRINT H

CONST FS! = 7.5
CONST FS! = 7.5
CONST FS# = 7.5
CONST FS = 7.5
PRINT FS

CONST Z = 0
CONST Z# = 0
CONST Z! = 0
CONST Z~& = 0
PRINT Z

CONST U~&& = 5
CONST U~&& = 5
CONST U~& = 5
CONST U~%% = 5
PRINT U

CONST N = -7
CONST N = -7
CONST N = -7.0
CONST N& = -7
PRINT N

CONST B = &HFF
CONST B = 255
CONST B = &B11111111
PRINT B

CONST S$ = "text"
CONST S$ = "text"
CONST S = "te" + "xt"
PRINT S$; LEN(S$)

CONST E$ = ""
CONST E = 0
PRINT LEN(E$)

CONST BIG = 3000000000
CONST BIG = 3000000000
CONST BIG&& = 3000000000
PRINT BIG

CONST HI = 1E2
CONST HI = 100
CONST HI = 1D2
PRINT HI

CONST R = 1 / 3
CONST R = 1 / 3
PRINT R

CONST X = A + 1
CONST X = 6
CONST Y = X * 2
CONST Y = 12
PRINT X; Y; INC_KEY; INC_NAME$; INC_RATIO

SHOW
SHOW2
SYSTEM

SUB SHOW
    CONST A = 9
    CONST A = 9
    CONST A = 9.0
    CONST L$ = "loc"
    CONST L$ = "loc"
    PRINT A; L$
END SUB

SUB SHOW2
    PRINT A
    CONST A = 5
    CONST A = 5
    PRINT A
END SUB
