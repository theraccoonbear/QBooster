' what the program gets for each answer of a dialog tool, and strings a shell or an option parser would take for something else (scripts/dialog-test.sh)
$CONSOLE:ONLY
DIM SHARED n&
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
say "end", ""
CLOSE #1
SYSTEM

SUB say (what$, answer$)
    PRINT #1, what$; " ["; answer$; "]"
END SUB
