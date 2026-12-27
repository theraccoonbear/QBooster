' an insertion sort over a STRING * n array parameter, reading the array as arr() and as arr$() and moving elements through a STRING variable, as the IDE's sort does
$CONSOLE:ONLY
REDIM names(1 TO 6) AS STRING * 8
names(1) = "pear"
names(2) = "apple"
names(3) = "fig"
names(4) = "cherry"
names(5) = "banana"
names(6) = "apple"
sort names()
FOR i = 1 TO 6
    PRINT i; "["; names(i); "]"
NEXT
sortd names()
FOR i = 1 TO 6
    PRINT i; "["; names(i); "]"
NEXT
SYSTEM

SUB sort (arr() AS STRING * 8)
    FOR i& = LBOUND(arr) + 1 TO UBOUND(arr)
        x$ = arr(i&)
        j& = i& - 1
        WHILE j& >= LBOUND(arr)
            IF arr(j&) <= x$ THEN EXIT WHILE
            arr$(j& + 1) = arr$(j&)
            j& = j& - 1
        WEND
        arr$(j& + 1) = x$
    NEXT i&
END SUB

SUB sortd (arr() AS STRING * 8)
    FOR i& = LBOUND(arr) + 1 TO UBOUND(arr)
        x$ = arr(i&)
        j& = i& - 1
        WHILE j& >= LBOUND(arr)
            IF arr(j&) >= x$ THEN EXIT WHILE
            arr(j& + 1) = arr(j&)
            j& = j& - 1
        WEND
        arr(j& + 1) = x$
    NEXT i&
END SUB
