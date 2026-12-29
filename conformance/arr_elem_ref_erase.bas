' ERASE of an array with constant bounds, and of an array element of a TYPE, empties the strings in place: a parameter, or an element of a TYPE parameter, stays an element of the array
$CONSOLE:ONLY
DEFLNG A-Z
TYPE inner
    k AS INTEGER
    s AS STRING
    w(1 TO 2) AS STRING
END TYPE
TYPE t
    n AS LONG
    s AS STRING
    i AS inner
    m(1 TO 3) AS inner
    v(1 TO 3) AS STRING
END TYPE
DIM SHARED u(5) AS t, w(5) AS STRING, one AS t
REDIM SHARED r(5) AS t
CALL fill: CALL text(w(3), 1): PRINT "["; w(3); "]"
CALL fill: CALL text(u(3).s, 1): PRINT "["; u(3).s; "]"; u(3).n
CALL fill: CALL text(u(3).i.s, 1): PRINT "["; u(3).i.s; "]"
CALL fill: CALL text(u(3).m(2).s, 1): PRINT "["; u(3).m(2).s; "]"
CALL fill: CALL text(u(3).m(2).w(1), 1): PRINT "["; u(3).m(2).w(1); "]"
CALL fill: CALL text(u(3).v(2), 1): PRINT "["; u(3).v(2); "]"
CALL fill: CALL text(r(3).m(2).s, 2): PRINT "["; r(3).m(2).s; "] "; r(3).s
CALL fill: CALL text(r(3).m(2).w(2), 2): PRINT "["; r(3).m(2).w(2); "]"
CALL fill: CALL text(r(3).v(2), 3): PRINT "["; r(3).v(2); "] "; r(3).m(2).s
CALL fill: CALL text(r(3).m(2).s, 4): PRINT "["; r(3).m(2).s; "]"; r(3).m(2).k
CALL fill: CALL text(r(3).v(2), 5): PRINT "["; r(3).v(2); "]"
CALL fill: CALL text(one.m(2).s, 6): PRINT "["; one.m(2).s; "] "; one.s
CALL fill: CALL text(one.v(2), 7): PRINT "["; one.v(2); "]"
CALL fill: CALL member(u(3), 1): PRINT "["; u(3).s; "]["; u(3).i.s; "]["; u(3).m(2).s; "]["; u(3).v(2); "]"; u(3).n
CALL fill: CALL member(r(3), 2): PRINT "["; r(3).s; "]["; r(3).i.s; "]["; r(3).m(2).s; "]["; r(3).v(2); "]"; r(3).n
CALL fill: CALL member(one, 6): PRINT "["; one.s; "]["; one.i.s; "]["; one.m(2).s; "]["; one.v(2); "]"; one.n
CALL fill: CALL middle(u(3)): PRINT "["; u(3).s; "]"
CALL fill: PRINT u(3).s + gone$(1); "["; u(3).s; "]"
CALL fill: PRINT r(3).m(2).s + gone$(2); "["; r(3).m(2).s; "]"
SYSTEM

SUB fill
    FOR j = 0 TO 5: w(j) = "w" + STR$(j): NEXT
    FOR j = 0 TO 5: CALL set(u(j), j): CALL set(r(j), j): NEXT
    CALL set(one, 9)
END SUB

SUB set (v AS t, j)
    v.n = j: v.s = "s" + STR$(j): v.i.k = j: v.i.s = "i" + STR$(j)
    FOR k = 1 TO 3
        v.m(k).k = k: v.m(k).s = "m" + STR$(j) + STR$(k): v.m(k).w(1) = "a" + STR$(k): v.m(k).w(2) = "b" + STR$(k)
        v.v(k) = "v" + STR$(j) + STR$(k)
    NEXT
END SUB

SUB clean (how)
    SELECT CASE how
        CASE 1: ERASE u, w
        CASE 2: ERASE r(3).m
        CASE 3: ERASE r(3).v
        CASE 4: REDIM r(3).m(1 TO 3)
        CASE 5: REDIM r(3).v(1 TO 3)
        CASE 6: ERASE one.m
        CASE 7: ERASE one.v
    END SELECT
END SUB

SUB churn
    DIM c(40) AS STRING
    FOR j = 0 TO 40: c(j) = "churn" + STR$(j): NEXT
END SUB

SUB text (x$, how)
    PRINT how; x$; " ";
    CALL clean(how): CALL churn
    PRINT "["; x$; "] ";
    x$ = "stored": CALL churn
    PRINT x$; " ";
END SUB

SUB member (v AS t, how)
    CALL clean(how): CALL churn
    PRINT how; "["; v.s; "]["; v.i.s; "]["; v.m(2).s; "]["; v.v(2); "]"; v.n; v.m(2).k;
    v.s = v.s + "+": v.i.s = v.i.s + "+": v.m(2).s = v.m(2).s + "+": v.v(2) = v.v(2) + "+": v.n = v.n + 1
END SUB

SUB middle (v AS t)
    CALL text(v.s, 1)
END SUB

FUNCTION gone$ (how)
    CALL clean(how): CALL churn
    gone$ = "gone"
END FUNCTION
