' expect: conformance/errors/swap_function.bas:4: error: Expected variable
$CONSOLE:ONLY
DIM a AS LONG
SWAP F&(1), a
SYSTEM

FUNCTION F& (n AS LONG)
    F& = n
END FUNCTION
