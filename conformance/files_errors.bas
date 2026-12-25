' FILES where nothing matches: the folder line is printed first, then error 53; a listing itself has the host's folder path, entry order and free space, so it is checked by hand against qb64pe (docs/adr/1328)
' requires: posix-paths
$CONSOLE:ONLY
ON ERROR GOTO handler
PRINT "missing folder"
FILES "nodir/*"
PRINT "missing file in a missing folder"
FILES "nodir/file.txt"
PRINT "absolute"
FILES "/qbooster-no-such-folder/*.txt"
PRINT "nested"
FILES "a/b/c/*"
PRINT "done"
SYSTEM
handler:
PRINT "error"; ERR; "on line"; _ERRORLINE
RESUME NEXT
