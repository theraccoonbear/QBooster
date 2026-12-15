' Probes: READ into every kind of target: suffixed names, SUB parameters (by reference), SUB/FUNCTION locals, module variables from a SUB, _FLOAT and SINGLE, FOR counters, and several variables in one READ with a SUB's DATA read from the module.
$CONSOLE:ONLY
DIM SHARED total AS LONG
DIM x AS _FLOAT, y AS SINGLE, k AS INTEGER
DIM n%, m&, p!, d#, t$, q&&

RESTORE first
READ n%, m&, p!, d#, t$, q&&
PRINT n%; m&; p!; d#; "["; t$; "]"; q&&
READ x, y
PRINT x; y
PRINT "FOR counter"
RESTORE counts
FOR k = 1 TO 3
    READ n%
    total = total + n%
NEXT
PRINT total
PRINT "SUB"
Sum 3
PRINT total
Pass n%, t$
PRINT n%; "["; t$; "]"
PRINT Fn&(2)
RESTORE words
READ t$, t$
PRINT t$
PRINT "END"
SYSTEM

first:
DATA 7, 70000, 1.5, 2.25, text, 9000000000
DATA 3.14159265358979, 2.5

counts:
DATA 1, 2, 3
words:
DATA zero, one

SUB Sum (cnt AS INTEGER)
    DIM i AS INTEGER, v AS INTEGER
    RESTORE counts
    FOR i = 1 TO cnt
        READ v
        total = total + v * 10
    NEXT
END SUB

SUB Pass (a AS INTEGER, b AS STRING)
    RESTORE nums
    READ a, b
    nums:
    DATA 41, passed
END SUB

FUNCTION Fn& (cnt AS INTEGER)
    DIM v AS LONG
    RESTORE bigs
    READ v
    Fn& = v * cnt
    EXIT FUNCTION
    bigs:
    DATA 100000
END FUNCTION
