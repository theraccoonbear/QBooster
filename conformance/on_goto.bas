' Probes: ON expr GOTO: selectors 1..n jump, 0, above n and rounding to 1 or n+1 fall through, a negative selector is error 5 and falls through, float and integer selector types, expression selectors, repeated labels, a single label, inside a SUB, and as the body of IF.
$CONSOLE:ONLY
DIM e AS INTEGER, i AS INTEGER, s AS SINGLE, d AS DOUBLE, u AS _UNSIGNED LONG, q AS _INTEGER64, b AS _BYTE
ON ERROR GOTO Trap

FOR i = -2 TO 5
    e = 0
    PRINT "i ="; i;
    ON i GOTO a1, a2, a3
    PRINT " fell through";
    GOTO a_end
    a1: PRINT " one"; : GOTO a_end
    a2: PRINT " two"; : GOTO a_end
    a3: PRINT " three";
    a_end:
    PRINT " e ="; e
NEXT

PRINT "float selectors"
FOR s = .25 TO 4 STEP .25
    PRINT s;
    ON s GOTO f1, f2, f3
    PRINT "none"
    GOTO f_end
    f1: PRINT "one": GOTO f_end
    f2: PRINT "two": GOTO f_end
    f3: PRINT "three"
    f_end:
NEXT

PRINT "double -0.5 and 2.5, 3.5"
d = -.5
ON d GOTO g1, g2, g3
PRINT "-.5 none, e ="; e
GOTO g_a
g1: PRINT "one": GOTO g_a
g2: PRINT "two": GOTO g_a
g3: PRINT "three"
g_a:
d = 2.5
ON d GOTO h1, h2, h3
PRINT "none"
GOTO h_a
h1: PRINT "one": GOTO h_a
h2: PRINT "two": GOTO h_a
h3: PRINT "three"
h_a:
d = 3.5
ON d GOTO j1, j2, j3
PRINT "none"
GOTO j_a
j1: PRINT "one": GOTO j_a
j2: PRINT "two": GOTO j_a
j3: PRINT "three"
j_a:

PRINT "other types"
u = 2
ON u GOTO k1, k2
PRINT "none": GOTO k_a
k1: PRINT "one": GOTO k_a
k2: PRINT "two"
k_a:
u = 4294967295
e = 0
ON u GOTO l1, l2
PRINT "u max: none, e ="; e: GOTO l_a
l1: PRINT "one": GOTO l_a
l2: PRINT "two"
l_a:
q = 4294967298
e = 0
ON q GOTO m1, m2, m3
PRINT "q wraps: none, e ="; e: GOTO m_a
m1: PRINT "one": GOTO m_a
m2: PRINT "two": GOTO m_a
m3: PRINT "three"
m_a:
b = 2
ON b GOTO n1, n2
PRINT "none": GOTO n_a
n1: PRINT "one": GOTO n_a
n2: PRINT "two"
n_a:
ON 1 + 1 GOTO o1, o2
PRINT "none": GOTO o_a
o1: PRINT "one": GOTO o_a
o2: PRINT "two"
o_a:
ON 2 GOTO p1, p1, p2
PRINT "none": GOTO p_a
p1: PRINT "one": GOTO p_a
p2: PRINT "two"
p_a:
ON 1 GOTO q1
PRINT "none": GOTO q_a
q1: PRINT "single label"
q_a:
ON 2 GOTO r1
PRINT "single label, selector 2: none"
r1:

PRINT "after IF"
i = 2
IF i = 2 THEN ON i GOTO t1, t2
PRINT "none": GOTO t_a
t1: PRINT "one": GOTO t_a
t2: PRINT "two"
t_a:

PRINT "in a sub"
InSub 1
InSub 2
InSub 3
InSub -1
SYSTEM

Trap:
e = ERR
PRINT " trap"; ERR;
RESUME NEXT

SUB InSub (n AS INTEGER)
    ON n GOTO s1, s2
    PRINT "  sub none"
    GOTO s_end
    s1: PRINT "  sub one": GOTO s_end
    s2: PRINT "  sub two"
    s_end:
END SUB
