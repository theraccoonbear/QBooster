' Backslash as a path separator in MKDIR, RMDIR and CHDIR on Linux and macOS (libqb sub_mkdir, sub_rmdir and sub_chdir): nested directories, a trailing backslash, errors for a missing parent (76) and a directory that is not empty (75)
' requires: posix-paths
$CONSOLE:ONLY
ON ERROR GOTO handler
DIM here AS STRING
here = _CWD$
MKDIR "pbd_one"
MKDIR "pbd_one\two"
PRINT _DIREXISTS("pbd_one/two")
MKDIR "pbd_one\three\"
PRINT _DIREXISTS("pbd_one/three")
MKDIR "pbd_one\two"
MKDIR "pbd_nodir\x"
RMDIR "pbd_one"
CHDIR "pbd_one\two"
PRINT _CWD$ = here + "pbd_one/two/"
CHDIR "..\three"
PRINT _CWD$ = here + "pbd_one/three/"
CHDIR "..\.."
PRINT _CWD$ = here
CHDIR "pbd_one\nothing"
CHDIR "pbd_one\\two\"
PRINT _CWD$ = here + "pbd_one/two/"
CHDIR here
RMDIR "pbd_one\two"
RMDIR "pbd_one\three\"
RMDIR "pbd_one\nothing"
RMDIR "pbd_one"
PRINT _DIREXISTS("pbd_one")
SYSTEM

handler:
PRINT "error"; ERR; "on line"; _ERRORLINE
RESUME NEXT
