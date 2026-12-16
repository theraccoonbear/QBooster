' PRINT USING item lists: values cycling through the format, fewer values than fields, ; and , between items, a trailing ; or , (no newline), PRINT items before USING, the format copied before the items run, PRINT USING in a SUB and in a FUNCTION called from an item
$CONSOLE:ONLY
PRINT USING "[##]"; 1; 2; 3
PRINT USING "[##]"; 1, 2, 3
PRINT USING "[##]"; 1; 2, 3
PRINT USING "<##|##>"; 1; 2; 3
PRINT USING "<##|##>"; 1; 2; 3; 4
PRINT USING "<##|##>"; 1
PRINT USING "a##b"; 1; 2
PRINT USING "[##]"; 7;
PRINT "next"
PRINT USING "[##]"; 8,
PRINT "next"
PRINT USING "[&]"; "a"; "b";
PRINT USING "[##]"; 9
PRINT "x"; USING "[##]"; 5
PRINT "x"; "y"; USING "[##]"; 5; 6
PRINT "x", USING "[##]"; 5
PRINT 3; USING "[##]"; 5;
PRINT "end"
f$ = "[##]"
PRINT USING f$; 1; setf(f$); 3
PRINT USING f$; "s"
PRINT USING "{##}"; inner(4); 5
show 6, "[#.#]"
SYSTEM

FUNCTION setf (s$)
    s$ = "<&>"
    setf = 2
END FUNCTION

FUNCTION inner (v)
    PRINT USING "(##)"; v;
    inner = v * 2
END FUNCTION

SUB show (v, f$)
    PRINT USING "sub " + f$; v
END SUB
