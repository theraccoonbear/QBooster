' expect: conformance/errors/open_lock.bas:3: error: OPEN with LOCK or SHARED is not supported yet
$CONSOLE:ONLY
OPEN "x.txt" FOR BINARY ACCESS READ LOCK WRITE AS #1
SYSTEM
