' PLAY X and = with VARPTR$: the forms and values that are error 5, and good ones between them. An error inside the string of an X comes with nothing after the X: qb64pe goes on with the rest at the next PLAY
$CONSOLE:ONLY
DIM SHARED e AS LONG
DIM a AS STRING, bad AS STRING, o AS STRING, digits AS STRING, nest AS STRING, fx AS STRING * 4, n AS INTEGER, v AS INTEGER
DIM q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64, ul AS _UNSIGNED LONG, l AS LONG, s AS SINGLE, d AS DOUBLE, f AS _FLOAT
ON ERROR GOTO handler
a = "L64 C": bad = "C Z": o = "C O": digits = "5": nest = "C X" + VARPTR$(bad): fx = "C D": n = 4
PLAY "MB T255 L64"
PLAY "X"
Show "X at the end"
PLAY "X" + LEFT$(VARPTR$(a), 2)
Show "X and two bytes"
PLAY "X" + VARPTR$(bad)
Show "X of a bad command"
PLAY "X" + VARPTR$(o)
Show "X of a command with no number"
PLAY "X" + VARPTR$(digits)
Show "X of a number alone"
PLAY "X" + VARPTR$(nest)
Show "bad command in the second string"
PLAY "C X" + VARPTR$(digits)
Show "number after the string"
PLAY "X" + VARPTR$(a)
Show "a good X"
PLAY "M X" + VARPTR$(a)
Show "X in an M command"
PLAY "O="
Show "= at the end"
PLAY "O=" + LEFT$(VARPTR$(n), 2)
Show "= and two bytes"
PLAY "O=" + VARPTR$(a)
Show "= of a string"
PLAY "O=" + VARPTR$(fx)
Show "= of a fixed-length string"
PLAY "O=" + CHR$(0) + RIGHT$(VARPTR$(n), 2)
Show "= of type 0"
PLAY "O=" + CHR$(7) + RIGHT$(VARPTR$(n), 2)
Show "= of type 7"
PLAY "O3=" + VARPTR$(n)
Show "digits before ="
PLAY "O=" + VARPTR$(n) + "3"
Show "digits after ="
PLAY "O=" + VARPTR$(n) + "=" + VARPTR$(n)
Show "= twice"
PLAY "C.=" + VARPTR$(n)
Show "dot before ="
PLAY "C"
Show "the note after it"
PLAY "=" + VARPTR$(n)
Show "= alone"
PLAY "=" + VARPTR$(n) + "C"
Show "= before a note"
PLAY "M=" + VARPTR$(n)
Show "= after M"
PLAY "O" + VARPTR$(n)
Show "no = "
PLAY "O=" + VARPTR$(n) + "."
Show "O=, dot"
PLAY "O=" + VARPTR$(n) + " C=" + VARPTR$(n) + "."
Show "a good ="
PLAY "O= " + VARPTR$(n)
Show "space after ="
PLAY "O =" + VARPTR$(n)
Show "space before ="
v = -1
PLAY "O=" + VARPTR$(v)
Show "O -1"
v = 7
PLAY "O=" + VARPTR$(v)
Show "O 7"
v = 8
PLAY "O=" + VARPTR$(v)
Show "O 8"
v = 0
PLAY "L=" + VARPTR$(v)
Show "L 0"
v = 64
PLAY "L=" + VARPTR$(v)
Show "L 64"
v = 65
PLAY "L=" + VARPTR$(v)
Show "L 65"
v = 0
PLAY "T=" + VARPTR$(v)
Show "T 0"
v = 31
PLAY "T=" + VARPTR$(v)
Show "T 31"
v = 256
PLAY "T=" + VARPTR$(v)
Show "T 256"
v = -3
PLAY "N=" + VARPTR$(v)
Show "N -3"
v = 84
PLAY "N=" + VARPTR$(v)
Show "N 84"
v = 85
PLAY "N=" + VARPTR$(v)
Show "N 85"
v = -1
PLAY "C=" + VARPTR$(v)
Show "C -1"
v = 64
PLAY "C=" + VARPTR$(v)
Show "C 64"
v = 65
PLAY "C=" + VARPTR$(v)
Show "C 65"
v = 0
PLAY "P=" + VARPTR$(v)
Show "P 0"
v = 65
PLAY "P=" + VARPTR$(v)
Show "P 65"
v = -1
PLAY "V=" + VARPTR$(v)
Show "V -1"
v = 100
PLAY "V=" + VARPTR$(v)
Show "V 100"
v = 101
PLAY "V=" + VARPTR$(v)
Show "V 101"
v = 0
PLAY "@=" + VARPTR$(v)
Show "@ 0"
v = 11
PLAY "@=" + VARPTR$(v)
Show "@ 11"
v = 101
PLAY "Q=" + VARPTR$(v)
Show "Q 101"
v = 101
PLAY "/=" + VARPTR$(v)
Show "/ 101"
v = -1
PLAY "\=" + VARPTR$(v)
Show "\ -1"
v = 101
PLAY "^=" + VARPTR$(v)
Show "^ 101"
v = 101
PLAY "_=" + VARPTR$(v)
Show "_ 101"
v = 101
PLAY "Y=" + VARPTR$(v)
Show "Y 101"
v = 101
PLAY "S=" + VARPTR$(v)
Show "S 101"
l = 2147483647
PLAY "T=" + VARPTR$(l)
Show "T LONG 2147483647"
ul = 2147483648
PLAY "T=" + VARPTR$(ul)
Show "T _UNSIGNED LONG 2147483648"
q = -2147483648
PLAY "T=" + VARPTR$(q)
Show "T _INTEGER64 -2147483648"
q = -2147483649
PLAY "T=" + VARPTR$(q)
Show "T _INTEGER64 -2147483649"
q = 4294967300
PLAY "T=" + VARPTR$(q)
Show "T _INTEGER64 4294967300"
uq = -1
PLAY "T=" + VARPTR$(uq)
Show "T _UNSIGNED _INTEGER64 18446744073709551615"
s = 1E10
PLAY "T=" + VARPTR$(s)
Show "T SINGLE 1E10"
s = -1E30
PLAY "T=" + VARPTR$(s)
Show "T SINGLE -1E30"
d = 2147483647.5
PLAY "T=" + VARPTR$(d)
Show "T DOUBLE 2147483647.5"
d = 2147483648
PLAY "T=" + VARPTR$(d)
Show "T DOUBLE 2147483648"
d = -2147483648.5
PLAY "T=" + VARPTR$(d)
Show "T DOUBLE -2147483648.5"
d = 1D300
PLAY "T=" + VARPTR$(d)
Show "T DOUBLE 1D300"
f = 1E30
PLAY "T=" + VARPTR$(f)
Show "T _FLOAT 1E30"
SYSTEM
handler:
e = ERR
RESUME NEXT
SUB Show (t AS STRING)
    PRINT t; ":"; e
    e = 0
END SUB
