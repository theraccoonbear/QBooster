' PLAY string errors: every malformed command is error 5; valid commands around them raise none. Prints the error number for each string, then that a later valid string still plays.
$CONSOLE:ONLY
DIM e AS LONG, s AS STRING
ON ERROR GOTO handler
s = "Z"
PLAY "MB " + s
PRINT "Z:"; e: e = 0
s = "O8"
PLAY "MB " + s
PRINT "O8:"; e: e = 0
s = "O"
PLAY "MB " + s
PRINT "O:"; e: e = 0
s = "O-1"
PLAY "MB " + s
PRINT "O-1:"; e: e = 0
s = "L0"
PLAY "MB " + s
PRINT "L0:"; e: e = 0
s = "L65"
PLAY "MB " + s
PRINT "L65:"; e: e = 0
s = "L"
PLAY "MB " + s
PRINT "L:"; e: e = 0
s = "T"
PLAY "MB " + s
PRINT "T:"; e: e = 0
s = "P0"
PLAY "MB " + s
PRINT "P0:"; e: e = 0
s = "P65"
PLAY "MB " + s
PRINT "P65:"; e: e = 0
s = "P"
PLAY "MB " + s
PRINT "P:"; e: e = 0
s = "N85"
PLAY "MB " + s
PRINT "N85:"; e: e = 0
s = "N"
PLAY "MB " + s
PRINT "N:"; e: e = 0
s = "C++"
PLAY "MB " + s
PRINT "C++:"; e: e = 0
s = "C-#"
PLAY "MB " + s
PRINT "C-#:"; e: e = 0
s = "C#5"
PLAY "MB " + s
PRINT "C#5:"; e: e = 0
s = "5"
PLAY "MB " + s
PRINT "5:"; e: e = 0
s = "C5."
PLAY "MB " + s
PRINT "C5.:"; e: e = 0
s = "O4."
PLAY "MB " + s
PRINT "O4.:"; e: e = 0
s = "L4."
PLAY "MB " + s
PRINT "L4.:"; e: e = 0
s = "V101"
PLAY "MB " + s
PRINT "V101:"; e: e = 0
s = "V"
PLAY "MB " + s
PRINT "V:"; e: e = 0
s = "@0"
PLAY "MB " + s
PRINT "@0:"; e: e = 0
s = "@11"
PLAY "MB " + s
PRINT "@11:"; e: e = 0
s = "@"
PLAY "MB " + s
PRINT "@:"; e: e = 0
s = "Q101"
PLAY "MB " + s
PRINT "Q101:"; e: e = 0
s = "Q"
PLAY "MB " + s
PRINT "Q:"; e: e = 0
s = "/101"
PLAY "MB " + s
PRINT "/101:"; e: e = 0
s = "\101"
PLAY "MB " + s
PRINT "\101:"; e: e = 0
s = "^101"
PLAY "MB " + s
PRINT "^101:"; e: e = 0
s = "_101"
PLAY "MB " + s
PRINT "_101:"; e: e = 0
s = "Y101"
PLAY "MB " + s
PRINT "Y101:"; e: e = 0
s = "Y"
PLAY "MB " + s
PRINT "Y:"; e: e = 0
s = "S101"
PLAY "MB " + s
PRINT "S101:"; e: e = 0
s = "S"
PLAY "MB " + s
PRINT "S:"; e: e = 0
s = "MX"
PLAY "MB " + s
PRINT "MX:"; e: e = 0
s = "M"
PLAY "MB " + s
PRINT "M:"; e: e = 0
s = "M5"
PLAY "MB " + s
PRINT "M5:"; e: e = 0
s = "ML5"
PLAY "MB " + s
PRINT "ML5:"; e: e = 0
s = "MB5"
PLAY "MB " + s
PRINT "MB5:"; e: e = 0
s = ".C"
PLAY "MB " + s
PRINT ".C:"; e: e = 0
s = "X"
PLAY "MB " + s
PRINT "X:"; e: e = 0
s = "X12"
PLAY "MB " + s
PRINT "X12:"; e: e = 0
s = "="
PLAY "MB " + s
PRINT "=:"; e: e = 0
s = "=1"
PLAY "MB " + s
PRINT "=1:"; e: e = 0
s = "5="
PLAY "MB " + s
PRINT "5=:"; e: e = 0
s = "C,"
PLAY "MB " + s
PRINT "C,:"; e: e = 0
s = ",C"
PLAY "MB " + s
PRINT ",C:"; e: e = 0
s = "C ,D"
PLAY "MB " + s
PRINT "C ,D:"; e: e = 0
s = "V+5"
PLAY "MB " + s
PRINT "V+5:"; e: e = 0
s = "S-5"
PLAY "MB " + s
PRINT "S-5:"; e: e = 0
s = "N40-"
PLAY "MB " + s
PRINT "N40-:"; e: e = 0
s = "C.5"
PLAY "MB " + s
PRINT "C.5:"; e: e = 0
s = "A64."
PLAY "MB " + s
PRINT "A64.:"; e: e = 0
s = "O3 O"
PLAY "MB " + s
PRINT "O3 O:"; e: e = 0
PLAY "MB T255 L64 C"
PRINT "valid after errors:"; e: e = 0
SYSTEM
handler:
e = ERR
RESUME NEXT
