' the dialogs answered as cancelled: the function forms give 0 or "", with every argument, with none and with some left out
' dialog
$CONSOLE:ONLY
PRINT "box"; _MESSAGEBOX; _MESSAGEBOX("title"); _MESSAGEBOX("title", "message"); _MESSAGEBOX("title", "message", "okcancel")
PRINT "box"; _MESSAGEBOX("title", "message", "yesno", "warning"); _MESSAGEBOX("title", "message", "yesnocancel", "question", 2)
PRINT "box"; _MESSAGEBOX(, "message"); _MESSAGEBOX(, , "YesNo"); _MESSAGEBOX("title", , , "error"); _MESSAGEBOX(, , , , 0)
PRINT "box"; _MESSAGEBOX("t", "m", "no such type", "no such icon", 9.4)
PRINT "input ["; _INPUTBOX$; "]["; _INPUTBOX$("title"); "]["; _INPUTBOX$("title", "message"); "]["; _INPUTBOX$("title", "message", "initial"); "]"
PRINT "input ["; _INPUTBOX$("title", "message", ""); "]["; _INPUTBOX$(, "message"); "]["; _INPUTBOX$(, , "initial"); "]"
PRINT "open ["; _OPENFILEDIALOG$; "]["; _OPENFILEDIALOG$("title"); "]["; _OPENFILEDIALOG$("title", "x.bas"); "]["; _OPENFILEDIALOG$("title", "x.bas", "*.bas|*.bi"); "]"
PRINT "open ["; _OPENFILEDIALOG$("title", "x.bas", "*.bas|*.bi", "BASIC files"); "]["; _OPENFILEDIALOG$("title", "", "*.bas", "BASIC files", -1); "]"
PRINT "open ["; _OPENFILEDIALOG$(, "x.bas"); "]["; _OPENFILEDIALOG$(, , "*.bas"); "]["; _OPENFILEDIALOG$(, , , "name"); "]["; _OPENFILEDIALOG$(, , , , 1); "]"
PRINT "save ["; _SAVEFILEDIALOG$; "]["; _SAVEFILEDIALOG$("title"); "]["; _SAVEFILEDIALOG$("title", "x.bas"); "]["; _SAVEFILEDIALOG$("title", "x.bas", "*.bas"); "]"
PRINT "save ["; _SAVEFILEDIALOG$("title", "x.bas", "*.bas|*.bi", "BASIC files"); "]["; _SAVEFILEDIALOG$(, "x.bas"); "]["; _SAVEFILEDIALOG$(, , "*.bas"); "]["; _SAVEFILEDIALOG$(, , , "name"); "]"
PRINT "folder ["; _SELECTFOLDERDIALOG$; "]["; _SELECTFOLDERDIALOG$("title"); "]["; _SELECTFOLDERDIALOG$("title", "."); "]["; _SELECTFOLDERDIALOG$(, "."); "]"
PRINT "colour"; _COLORCHOOSERDIALOG; _COLORCHOOSERDIALOG("title"); _COLORCHOOSERDIALOG("title", &HFF102030); _COLORCHOOSERDIALOG(, 255)
PRINT "colour"; _COLORCHOOSERDIALOG("title", 1.5); _COLORCHOOSERDIALOG("title", 4279312947~&); _COLORCHOOSERDIALOG("title", -1)
IF _MESSAGEBOX("Save?", "The program was changed.", "yesno") = 1 THEN PRINT "yes" ELSE PRINT "no"
IF _INPUTBOX$("Name?") = "" THEN PRINT "no name"
SYSTEM
