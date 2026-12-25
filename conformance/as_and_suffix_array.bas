' An array declared AS type and an array of the same name with another type suffix: two arrays; same-type suffix is the same array
$CONSOLE:ONLY
DIM arr(3) AS LONG
arr(1) = 11
arr$(2) = "s2"
arr%(1) = 5
arr&(2) = 22
PRINT arr(1); arr(2); arr$(2); arr$(1); "|"; arr%(1); arr&(1); arr&(2)
SYSTEM
