' _WAVE evaluates its operands from right to left: the length before the voice (docs/adr/1822-element-address-last.md)
$CONSOLE:ONLY
DEFLNG A-Z
DIM SHARED lg$
DIM w(31) AS _BYTE
FOR i = 0 TO 31: w(i) = i: NEXT
_WAVE t(1), w(), t(16)
PRINT "3 operands:"; lg$: lg$ = ""
_WAVE t(2), w()
PRINT "2 operands:"; lg$
SYSTEM
FUNCTION t (n)
    lg$ = lg$ + STR$(n)
    t = n
END FUNCTION
