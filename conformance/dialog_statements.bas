' _MESSAGEBOX and _NOTIFYPOPUP as statements: every argument may be left out, and their arguments are evaluated
' dialog
$CONSOLE:ONLY
_MESSAGEBOX
_MESSAGEBOX "title"
_MESSAGEBOX "title",
_MESSAGEBOX "title", "message"
_MESSAGEBOX "title", "message", "warning"
_MESSAGEBOX , "message"
_MESSAGEBOX , , "error"
_MESSAGEBOX "title", , "info"
_MESSAGEBOX ("title"), ("message")
PRINT "message boxes"
_NOTIFYPOPUP
_NOTIFYPOPUP "title"
_NOTIFYPOPUP "title",
_NOTIFYPOPUP "title", "message"
_NOTIFYPOPUP "title", "message", "error"
_NOTIFYPOPUP , "message"
_NOTIFYPOPUP , , "warning"
_NOTIFYPOPUP "title", , "info"
PRINT "notifications"
_MESSAGEBOX say$("title"), say$("message"), say$("icon")
_NOTIFYPOPUP say$("title"), say$("message"), say$("icon")
n& = _MESSAGEBOX(say$("title"), say$("message"), say$("type"), say$("icon"), LEN(say$("button")))
a$ = _INPUTBOX$(say$("title"), say$("message"), say$("initial"))
a$ = _OPENFILEDIALOG$(say$("title"), say$("path"), say$("patterns"), say$("name"), LEN(say$("several")))
a$ = _SAVEFILEDIALOG$(say$("title"), say$("path"), say$("patterns"), say$("name"))
a$ = _SELECTFOLDERDIALOG$(say$("title"), say$("path"))
c~& = _COLORCHOOSERDIALOG(say$("title"), LEN(say$("colour")))
PRINT "done"; n&; LEN(a$); c~&
SYSTEM

FUNCTION say$ (s$)
    PRINT s$; " ";
    say$ = s$
END FUNCTION
