' expect: conformance/errors/open_access_missing.bas:3: error: expected READ, WRITE or READ WRITE after ACCESS, found 'AS'
$CONSOLE:ONLY
OPEN "x.txt" FOR BINARY ACCESS AS #1
SYSTEM
