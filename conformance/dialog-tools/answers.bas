' what the program gets for each answer of a dialog tool, and strings a shell or an option parser would take for something else (scripts/dialog-test.sh)
$CONSOLE:ONLY
DIM SHARED n&, start$, moved$
start$ = _CWD$
OPEN "result.txt" FOR OUTPUT AS #1
quote$ = CHR$(34)
title$ = "a " + quote$ + "b" + quote$ + " 'c' $(touch pwned) `touch pwned` ; touch pwned & | > pwned"
text$ = "--help 'x' $HOME" + CHR$(10) + "-second line " + quote$ + " \n 100% a_b <i>&amp;"
say "input", _INPUTBOX$(title$, text$, "--file=" + quote$ + "$(touch pwned)" + quote$)
say "input, no initial text", _INPUTBOX$("-t", "-m")
say "input, password", _INPUTBOX$("t", "m", "")
say "input, empty answer", _INPUTBOX$("t", "m", "d")
say "input, cancelled", _INPUTBOX$("t", "m", "d")
say "open", _OPENFILEDIALOG$(title$, "-dir/$(touch pwned) 'x'.bas", "*.bas|*.b'i|-x", "BASIC " + quote$ + "$(touch pwned)")
say "open, no such file", _OPENFILEDIALOG$("t", "", "*.bas|*.bi")
say "open, no pattern", _OPENFILEDIALOG$("t", "/tmp/x.bas", "", "unused")
say "open, a directory", _OPENFILEDIALOG$("t", "")
say "open, cancelled", _OPENFILEDIALOG$("t", "")
say "several", _OPENFILEDIALOG$("t", "", "*.txt", "Text", -1)
say "several, one chosen", _OPENFILEDIALOG$("t", "", "*.txt", "Text", 1)
say "several, one missing", _OPENFILEDIALOG$("t", "", "*.txt", "Text", 2)
say "save", _SAVEFILEDIALOG$(title$, "--new 'x'.bas", "*.bas", "BASIC")
say "save, no name", _SAVEFILEDIALOG$("t")
say "save, in a directory", _SAVEFILEDIALOG$("t", "sub/x.bas", "*.bas")
say "save, no such directory", _SAVEFILEDIALOG$("t", "x.bas")
say "save, bad name", _SAVEFILEDIALOG$("t", "x.bas")
say "save, cancelled", _SAVEFILEDIALOG$("t", "x.bas")
say "folder", _SELECTFOLDERDIALOG$(title$, "--sub $(touch pwned)")
say "folder, a file", _SELECTFOLDERDIALOG$("t")
say "folder, cancelled", _SELECTFOLDERDIALOG$("t", "/tmp")
say "colour", HEX$(_COLORCHOOSERDIALOG(title$, &HFF102030))
say "colour, 2nd form", HEX$(_COLORCHOOSERDIALOG("t"))
say "colour, black", HEX$(_COLORCHOOSERDIALOG("t", &H80FFFFFF))
say "colour, cancelled", HEX$(_COLORCHOOSERDIALOG("t", 255))
_NOTIFYPOPUP title$, text$, "WARNING"
_NOTIFYPOPUP , "-only a message", "error"
_NOTIFYPOPUP "--only a title"
say "save, no extension typed", _SAVEFILEDIALOG$("t", "", "*.bas", "BASIC")
say "save, no extension typed, two patterns", _SAVEFILEDIALOG$("t", "old.bas", "*.bas|*.txt", "BASIC")
say "save, another extension typed", _SAVEFILEDIALOG$("t", "old.bas", "*.bas", "BASIC")
say "several, all missing", _OPENFILEDIALOG$("t", "", "*.txt", "Text", -1)
say "several, one chosen and missing", _OPENFILEDIALOG$("t", "", "*.txt", "Text", -1)
say "open, | in the name", _OPENFILEDIALOG$("t", "")
say "open, two names where one is allowed", _OPENFILEDIALOG$("t", "")
say "several, | in the name", _OPENFILEDIALOG$("t", "", "", "", -1)
say "save, | in the name", _SAVEFILEDIALOG$("t", "")
say "save, a file that exists", _SAVEFILEDIALOG$("t", "one.txt")
say "save, the name of a directory", _SAVEFILEDIALOG$("t", "sub")
say "save, a directory and a slash", _SAVEFILEDIALOG$("t", "sub/")
say "save, no such directory and a slash", _SAVEFILEDIALOG$("t", "")
accented$ = CHR$(195) + CHR$(169) + " " + CHR$(230) + CHR$(151) + CHR$(165) + ".txt"
say "open, not ASCII", _OPENFILEDIALOG$("t", accented$)
say "several, not ASCII", _OPENFILEDIALOG$("t", "", "", "", -1)
say "save, not ASCII", _SAVEFILEDIALOG$("t", accented$)
say "open, spaces at the end", _OPENFILEDIALOG$("t", "")
say "several, spaces at the end", _OPENFILEDIALOG$("t", "", "", "", -1)
say "save, spaces at the end", _SAVEFILEDIALOG$("t", "")
say "open, in another directory", _OPENFILEDIALOG$("t", "sub/")
say "several, four missing", _OPENFILEDIALOG$("t", "", "", "", -1)
say "several, missing, | at the end", _OPENFILEDIALOG$("t", "", "", "", -1)
say "several, missing, | at the start", _OPENFILEDIALOG$("t", "", "", "", -1)
say "several, missing, two | between them", _OPENFILEDIALOG$("t", "", "", "", -1)
say "dialogs that changed _CWD$", moved$
say "end", ""
CLOSE #1
SYSTEM

SUB say (what$, answer$)
    PRINT #1, what$; " ["; answer$; "]"
    IF _CWD$ <> start$ THEN moved$ = moved$ + what$ + ";": CHDIR start$
END SUB
