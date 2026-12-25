' expect: conformance/errors/type_dot_function.bas:3: error: Invalid expression
$CONSOLE:ONLY
PRINT f&(1).b
SYSTEM
FUNCTION f& (x)
    f& = x
END FUNCTION
