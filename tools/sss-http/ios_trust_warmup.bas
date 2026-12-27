' ios_trust_warmup.bas -- waits until the simulator's trust daemon answers HTTPS trust evaluations
' (docs/adr/1521-*.md, issue #571): one good chain and each kind of chain the OS rejects are fetched
' with the probe's calls until each gives the CURLcode the probe expects (0, then 60). trustd
' answers nothing for seconds to minutes after a simulator boots, and a SecTrust evaluation cannot
' be interrupted, so the probe's own transfers would time out (28) instead of ending with 60.
' Prints one line per URL: its name, the attempts it took and the seconds. Each attempt is one
' transfer, which ends at its own 5 or 10 s limit; at most MAXTRIES attempts are made.
' usage: ios_trust_warmup GOOD_PORT UNTRUSTED_PORT MISMATCH_PORT EXPIRED_PORT
$CONSOLE:ONLY
OPTION _EXPLICIT

DECLARE LIBRARY "curl_qb64"
    FUNCTION http_curl_init%& ALIAS "curl_easy_init"
    SUB http_curl_cleanup ALIAS "curl_easy_cleanup" (BYVAL httpH%&)
    FUNCTION http_multi_init%& ALIAS "curl_multi_init"
    SUB http_multi_perform ALIAS "curl_multi_perform" (BYVAL httpM%&, httpN AS LONG)
    SUB http_multi_remove ALIAS "curl_multi_remove_handle" (BYVAL httpM%&, BYVAL httpH%&)
    FUNCTION http_last_curlcode& ALIAS "qb64_curl_last_curlcode" (BYVAL httpM%&)
    FUNCTION http_get_setup& ALIAS "qb64_http_get" (BYVAL httpGEH%&, BYVAL httpGMH%&, httpGUrl AS STRING, BYVAL httpGUrlLen AS LONG, httpGKey AS STRING, BYVAL httpGKeyLen AS LONG)
    SUB http_cleanup_slist ALIAS "qb64_http_cleanup_slist"
END DECLARE

CONST MAXTRIES = 12

DIM SHARED multiH AS _OFFSET, failed AS LONG
DIM p$(1 TO 4), cmd$, i AS LONG, sp AS LONG
cmd$ = COMMAND$ + " "
FOR i = 1 TO 4
    sp = INSTR(cmd$, " ")
    p$(i) = LEFT$(cmd$, sp - 1)
    cmd$ = MID$(cmd$, sp + 1)
NEXT

multiH = http_multi_init%&
failed = 0
Warm "good", "https://localhost:" + p$(1) + "/get_ok", 0
Warm "untrusted CA", "https://localhost:" + p$(2) + "/get_ok", 60
Warm "name mismatch", "https://localhost:" + p$(3) + "/get_ok", 60
Warm "expired", "https://localhost:" + p$(4) + "/get_ok", 60
IF failed THEN
    PRINT "trust warm-up FAILED"
    SYSTEM 1
END IF
PRINT "trust warm-up ok"
SYSTEM

SUB Warm (label$, url$, want AS LONG)
    DIM tries AS LONG, got AS LONG, t0 AS DOUBLE
    t0 = TIMER
    got = -1
    DO WHILE tries < MAXTRIES AND got <> want
        tries = tries + 1
        got = Attempt&(url$)
    LOOP
    PRINT "warm "; label$; ": attempts"; tries; ", seconds"; INT(TIMER - t0 + .5); ", curlcode"; got
    IF got <> want THEN failed = 1
END SUB

FUNCTION Attempt& (url$)
    DIM e AS _OFFSET, r AS LONG, n AS LONG, k$, t AS DOUBLE
    e = http_curl_init%&
    k$ = "mock-key"
    r = http_get_setup&(e, multiH, url$, LEN(url$), k$, LEN(k$))
    t = TIMER
    DO
        http_multi_perform multiH, n
        IF n = 0 THEN EXIT DO
        _DELAY 0.005
    LOOP UNTIL TIMER - t > 15
    Attempt& = http_last_curlcode&(multiH)
    ' the GET's own limit is 10 s (curl_qb64.h): a transfer that waits on the trust evaluation
    ' still ends at it (28), so an attempt past the limit and a margin is a defect
    IF TIMER - t > 12 THEN
        PRINT "attempt overran its deadline: seconds"; INT(TIMER - t + .5)
        failed = 1
    END IF
    http_multi_remove multiH, e
    http_curl_cleanup e
    http_cleanup_slist
END FUNCTION
