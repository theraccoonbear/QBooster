' Comparison operators spelled ><, =< and =>, and any two of < = > with spaces between them; in CONST, expressions, IF, ELSEIF, SELECT CASE IS, DO WHILE and LOOP UNTIL, for each numeric type and strings
$CONSOLE:ONLY
CONST k1 = 2 >< 3, k2 = 2 =< 3, k3 = 2 => 3, k4 = 3 > < 3, k5 = 3 = < 4, k6 = 3 < = 4, k7 = 3 > = 4, k8 = 3 < > 4, k9 = 3 = > 4
PRINT k1; k2; k3; k4; k5; k6; k7; k8; k9
x = 2: y = 3
PRINT x >< y; x =< y; x => y; x > < y; x = < y; x < = y; x > = y; x < > y; x = > y; x >  < y; x =   > y
PRINT x><y; x=<y; x=>y
PRINT "a" >< "b"; "a" =< "b"; "a" => "b"; "b" > < "b"; "b" = > "b"
b%% = 5: i% = 5: l& = 5: q&& = 5: ub~%% = 5: ui~% = 5: ul~& = 5: uq~&& = 5: s! = 5: dd# = 5: ff## = 5
PRINT b%% >< 4; i% =< 4; l& => 4; q&& >< 5; ub~%% =< 5; ui~% => 6; ul~& >< 5; uq~&& =< 4; s! => 5.5; dd# >< 5.5; ff## =< 5
DIM o AS _OFFSET: o = 5: PRINT o >< 5; o => 4
IF x >< y THEN PRINT "ne"
IF x => 2 THEN PRINT "ge"
IF x =< 2 THEN PRINT "le"
IF x => 3 THEN
    PRINT "no"
ELSEIF y =< 3 THEN
    PRINT "elseif le"
END IF
SELECT CASE x
    CASE IS => 3: PRINT "case no"
    CASE IS =< 2: PRINT "case le"
END SELECT
SELECT CASE x
    CASE IS >< 5: PRINT "case ne"
END SELECT
z = x >< 2: PRINT z
DO WHILE x =< 3: x = x + 1: LOOP: PRINT x
DO: x = x - 1: LOOP UNTIL x => 10 OR x =< 0: PRINT x
PRINT 1.5 >< 1.5; 2&& => 3&&; 2~& =< 1~&; 2# >< 2.5#
PRINT (1 >< 2) + (3 => 3) * 2; NOT (1 =< 0)
SYSTEM
