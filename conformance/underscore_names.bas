' Names with a leading double underscore, and underscores inside a name, are ordinary variables (a single leading underscore is rejected: errors/underscore_name_*)
$CONSOLE:ONLY
__x = 5
__s$ = "text"
DIM __d AS LONG
a_b = 7
a_b_c% = 8
DIM __arr(3) AS INTEGER
__arr(2) = 9
PRINT __x; __s$; __d; a_b; a_b_c%; __arr(2)
SYSTEM
