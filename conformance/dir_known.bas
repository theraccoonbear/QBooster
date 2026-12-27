' _DIR$: every name of a known folder gives the same answer, with a trailing slash; an unknown name is the Desktop; a missing folder is the home folder
$CONSOLE:ONLY
DIM home AS STRING
home = _DIR$("home")
PRINT RIGHT$(home, 1); LEN(home) > 1
PRINT _DIR$("HOME") = home; _DIR$("user") = home; _DIR$("Profile") = home; _DIR$("userprofile") = home; _DIR$("user profile") = home
PRINT _DIR$("documents") = _DIR$("TEXT"); _DIR$("document") = _DIR$("my documents")
PRINT _DIR$("music") = _DIR$("audio"); _DIR$("sound") = _DIR$("sounds"); _DIR$("my music") = _DIR$("music")
PRINT _DIR$("pictures") = _DIR$("image"); _DIR$("photos") = _DIR$("dcim"); _DIR$("camera roll") = _DIR$("camera")
PRINT _DIR$("videos") = _DIR$("movie"); _DIR$("movies") = _DIR$("my videos")
PRINT _DIR$("downloads") = _DIR$("download")
PRINT _DIR$("desktop") = _DIR$("nothing"); _DIR$("") = _DIR$("desktop")
PRINT _DIR$("appdata") = _DIR$("application data"); _DIR$("program data") = _DIR$("data")
PRINT _DIR$("localappdata") = _DIR$("local data"); _DIR$("programdata") = _DIR$("common program data")
PRINT _DIR$("userfont") = _DIR$("user fonts")
PRINT _DIR$("tmp") = _DIR$("temp"); _DIR$("temp files") = _DIR$("temp")
PRINT _DIR$("programfiles") = _DIR$("program files(x86)"); _DIR$("program files x86") = _DIR$("programfiles")
PRINT _DIR$("fonts") = _DIR$("font")
PRINT RIGHT$(_DIR$("temp"), 1); RIGHT$(_DIR$("desktop"), 1); RIGHT$(_DIR$("fonts"), 1)
PRINT LEN(_DIR$("documents")) >= LEN(home)
SYSTEM
