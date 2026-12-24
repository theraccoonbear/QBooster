' _LOGTRACE, _LOGINFO, _LOGWARN, _LOGERROR print nothing and evaluate their text once; _LOGMINLEVEL is 5 while logging is off
$CONSOLE:ONLY
DIM n AS LONG, s AS STRING
PRINT "min"; _LOGMINLEVEL
_LOGTRACE "trace"
_LOGINFO "info"
_LOGWARN "warn"
_LOGERROR "error"
s = "var"
_LOGINFO s
_LOGWARN s + " text"
_LOGERROR ""
_LOGTRACE bump$
_LOGINFO bump$
_LogWarn bump$
_LOGERROR bump$
PRINT "bumped"; n
n = _LOGMINLEVEL
PRINT n; _LOGMINLEVEL + 1
SYSTEM

FUNCTION bump$
    SHARED n AS LONG
    n = n + 1
    bump$ = "x"
END FUNCTION
