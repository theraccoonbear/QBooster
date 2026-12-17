' Paths and file errors as a POSIX C library gives them: _CWD$, _STARTDIR$ and COMMAND$(0) start with "/", CHDIR "/"; NAME of a file onto a directory and of a directory onto a file, RMDIR ".", _WRITEFILE to a directory
' requires: posix-files
$CONSOLE:ONLY
DIM c AS STRING
ON ERROR GOTO handler
c = _CWD$
PRINT LEFT$(c, 1) = "/"; LEFT$(_STARTDIR$, 1) = "/"; LEFT$(COMMAND$(0), 1) = "/"
MKDIR "fp_dir.tmp"
OPEN "fp_file.tmp" FOR OUTPUT AS #1: CLOSE #1
PRINT "file onto a directory"
NAME "fp_file.tmp" AS "fp_dir.tmp"
PRINT "directory onto a file"
NAME "fp_dir.tmp" AS "fp_file.tmp"
PRINT _FILEEXISTS("fp_file.tmp"); _DIREXISTS("fp_dir.tmp")
PRINT "rmdir dot"
RMDIR "."
PRINT "writefile to a directory"
_WRITEFILE "fp_dir.tmp", "x"
PRINT _DIREXISTS("fp_dir.tmp")
KILL "fp_file.tmp"
RMDIR "fp_dir.tmp"
PRINT "chdir to the root"
CHDIR "/"
PRINT _CWD$
CHDIR "fp_missing.tmp"
PRINT _CWD$
CHDIR c
PRINT _CWD$ = c
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR; "line"; _ERRORLINE
RESUME NEXT
