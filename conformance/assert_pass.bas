' _ASSERT under $ASSERTS: true conditions of each numeric type, with and without a message, in a SUB and a FUNCTION
$CONSOLE:ONLY
$ASSERTS
DIM i AS INTEGER, l AS LONG, d AS DOUBLE, s AS SINGLE, b AS _BYTE, q AS _INTEGER64, a$
i = -1: l = 7: d = 0.6: s = 2.5: b = -128: q = 3: a$ = "x"
_ASSERT -1
PRINT "literal -1"
_ASSERT 1, "one"
PRINT "literal 1 with a message"
_ASSERT i
PRINT "INTEGER"
_ASSERT l, "LONG " + STR$(l)
PRINT "LONG"
_ASSERT d
PRINT "DOUBLE 0.6"
_ASSERT s
PRINT "SINGLE 2.5"
_ASSERT b
PRINT "_BYTE"
_ASSERT q
PRINT "_INTEGER64"
_ASSERT a$ = "x", "a$"
PRINT "comparison"
_ASSERT 65537
PRINT "65537"
l = 65536
_ASSERT l
PRINT "LONG 65536"
q = 4294967297
_ASSERT q
PRINT "_INTEGER64 4294967297"
_ASSERT -65535
PRINT "-65535"
_ASSERT 1.5
PRINT "1.5"
_ASSERT -0.6
PRINT "-0.6"
check 5
PRINT f(2)
_ASSERT 1, ""
PRINT "empty message"
_assert 1
PRINT "lower case"
SYSTEM

SUB check (n AS INTEGER)
    _ASSERT n > 0, "n must be positive"
    PRINT "in SUB"; n
END SUB

FUNCTION f (n)
    _ASSERT n
    f = n * 2
END FUNCTION
