' PRINT without a separator next to a string literal: a ';' goes in after a string the next element cannot continue and before a string the element before cannot lead into; not in PRINT USING, not where an operator joins them
$CONSOLE:ONLY
PRINT 123"abc"
PRINT "abc"123
PRINT .23"abc"; "abc".23
PRINT 23e+5"abc"; 23d-1"abc"; "abc"23e+1
PRINT "abc"&H10; "abc"&O7; "abc"&B11
PRINT 12%"abc"; 12&&"abc"; 1.5#"abc"; 7~&"abc"
x$ = "hi": PRINT x$"abc"; "abc"x$
n = 12: PRINT n"abc"
PRINT "abc"n
PRINT INT(1.1)"abc"; "abc"INT(1.1)
PRINT "abc""def"23
PRINT "a" "b" "c"
PRINT "abc" - 1; "abc" -1
PRINT "q"(1 + 2); (1 + 2)"q"
PRINT 3 + 4"x"; "x"3 + 4
PRINT "s"SPC(2)"t"; "t"TAB(20)"u"
PRINT LEN("ab")"c"; "c"LEN("ab")
DIM arr(2): arr(1) = 7: PRINT arr(1)"x"; "x"arr(1)
TYPE pt
    v AS INTEGER
END TYPE
DIM p AS pt: p.v = 9: PRINT p.v"y"; "y"p.v
PRINT "abc"+"def"; "abc"+"def""g"
PRINT "abc">"def"; "abc"<"def"; "abc">="def"; "abc"<="def"; "abc"=>"def"; "abc"=<"def"; "abc"="def"; "abc"<>"def"
PRINT ("abc") + "def"; LEN("foo")
PRINT "abc" ; "def"
PRINT INT("hello" <> "world")
PRINT "end""";
PRINT "x"
IF n > 1 THEN PRINT "then"n ELSE PRINT "else"n
IF n > 100 THEN PRINT "then"n ELSE PRINT "else"n
PRINT USING "##"; 5
PRINT "a": PRINT "b"1
SYSTEM
