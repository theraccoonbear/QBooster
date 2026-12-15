' VAL: leading spaces, signs, decimals, exponents, &H/&O/&B, trailing junk, embedded spaces, empty strings, result type
$CONSOLE:ONLY
PRINT VAL("123"); VAL("  42"); VAL("-7"); VAL("+7"); VAL("3.25"); VAL(".5"); VAL("-.5"); VAL("1E3"); VAL("1.5e-2"); VAL("2D2")
PRINT VAL(""); VAL("abc"); VAL("12abc"); VAL("1 2 3"); VAL(" - 4"); VAL("1,000"); VAL("--5"); VAL("1e"); VAL("1e+"); VAL("."); VAL("5.")
PRINT VAL("&HFF"); VAL("&hff"); VAL("&HFFFF"); VAL("&HFFFFFFFF"); VAL("&O17"); VAL("&B101"); VAL("&H"); VAL("&HG")
PRINT VAL("0.1"); VAL("123456789"); VAL("1234567890123"); VAL("3.14159265358979"); VAL("1E+400")
PRINT VAL("12" + CHR$(0) + "3"); VAL(CHR$(9) + "8"); VAL("7" + CHR$(10))
x! = VAL("0.1"): PRINT x!
d# = VAL("0.1"): PRINT d#
i% = VAL("2.5"): PRINT i%
SYSTEM
