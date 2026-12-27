' curl_qb64_https_probe.bas -- the curl_qb64 calls of SSS's src/sys/http.bas against
' HTTPS, redirects, chunked and close-delimited bodies, the request as sent, and the
' CURLcodes SSS can see: 6, 7, 22, 28, 35, 52, 60. The server is tools/sss-http/tls_relay.c
' in front of SSS's mock. scripts/sss-http-test.sh builds this program with qb64pe, next
' to a copy of SSS's curl_qb64.h, and with qbooster; the outputs must be the same
' (docs/adr/1465-*.md).
' SSS's GET never follows a redirect: curl_qb64.h sets option 80, CURLOPT_HTTPGET, where
' its comment says FOLLOWLOCATION (52). So the redirect cases show the 302 itself and
' CURLcode 47 cannot occur.
' usage: curl_qb64_https_probe PLAIN_PORT GOOD_PORT UNTRUSTED_PORT MISMATCH_PORT EXPIRED_PORT CLOSED_PORT [warm]
$CONSOLE:ONLY
OPTION _EXPLICIT

DECLARE LIBRARY "curl_qb64"
    FUNCTION http_curl_init%& ALIAS "curl_easy_init"
    SUB http_curl_cleanup ALIAS "curl_easy_cleanup" (BYVAL httpH%&)
    FUNCTION http_multi_init%& ALIAS "curl_multi_init"
    SUB http_multi_perform ALIAS "curl_multi_perform" (BYVAL httpM%&, httpN AS LONG)
    SUB http_multi_remove ALIAS "curl_multi_remove_handle" (BYVAL httpM%&, BYVAL httpH%&)
    FUNCTION http_response_code& ALIAS "qb64_curl_response_code" (BYVAL httpH%&)
    FUNCTION http_resp_body_len& ALIAS "qb64_resp_body_length"
    FUNCTION http_resp_hdrs_len& ALIAS "qb64_resp_hdrs_length"
    SUB http_get_body ALIAS "qb64_get_body" (buf AS STRING, BYVAL maxLen AS LONG)
    SUB http_get_hdrs ALIAS "qb64_get_hdrs" (buf AS STRING, BYVAL maxLen AS LONG)
    FUNCTION http_last_curlcode& ALIAS "qb64_curl_last_curlcode" (BYVAL httpM%&)
    SUB http_curl_error_str ALIAS "qb64_curl_error_str" (BYVAL httpCode AS LONG, buf AS STRING, BYVAL maxLen AS LONG)
    FUNCTION http_post_setup& ALIAS "qb64_http_post" (BYVAL httpEH%&, BYVAL httpMH%&, httpUrl AS STRING, BYVAL httpUrlLen AS LONG, httpKey AS STRING, BYVAL httpKeyLen AS LONG, httpBody AS STRING, BYVAL httpBodyLen AS LONG)
    FUNCTION http_get_setup& ALIAS "qb64_http_get" (BYVAL httpGEH%&, BYVAL httpGMH%&, httpGUrl AS STRING, BYVAL httpGUrlLen AS LONG, httpGKey AS STRING, BYVAL httpGKeyLen AS LONG)
    SUB http_cleanup_slist ALIAS "qb64_http_cleanup_slist"
END DECLARE

DIM SHARED multiH AS _OFFSET
DIM p$(1 TO 6), cmd$, i AS LONG, sp AS LONG
cmd$ = COMMAND$ + " "
FOR i = 1 TO 6
    sp = INSTR(cmd$, " ")
    p$(i) = LEFT$(cmd$, sp - 1)
    cmd$ = MID$(cmd$, sp + 1)
NEXT
DIM plain$, good$, untrusted$, mismatch$, expired$, closed$
plain$ = "http://127.0.0.1:" + p$(1)
good$ = "https://localhost:" + p$(2)
untrusted$ = "https://localhost:" + p$(3)
mismatch$ = "https://localhost:" + p$(4)
expired$ = "https://localhost:" + p$(5)
closed$ = p$(6)

multiH = http_multi_init%&
' The first HTTPS evaluations of a process on the iOS Simulator may block in its trust daemon for
' a minute (docs/adr/1642-*.md); the cases below must not be the ones that wait for it. With a seventh
' argument, "warm", it first GETs each server until it answers as the cases expect; it prints nothing.
' (Without it the probe runs the cases at once: the Android system-store run has no trusted test CA.)
IF LEFT$(cmd$, 4) = "warm" THEN
    WarmUp "good", good$ + "/get_ok", 0
    WarmUp "untrusted CA", untrusted$ + "/get_ok", 60
    WarmUp "name mismatch", mismatch$ + "/get_ok", 60
    WarmUp "expired", expired$ + "/get_ok", 60
END IF
PRINT "multi nonzero"; multiH <> 0

Transfer "POST https /fast", 0, good$ + "/fast", "{" + CHR$(34) + "a" + CHR$(34) + ":1}"
Transfer "POST https /fail (22)", 0, good$ + "/fail", "{}"
Transfer "POST https /nothing", 0, good$ + "/nothing", "{}"
Transfer "GET https /get_ok", 1, good$ + "/get_ok", ""
Transfer "GET https /missing", 1, good$ + "/missing", ""
Transfer "POST https /echo", 0, good$ + "/echo", "{" + CHR$(34) + "k" + CHR$(34) + ":" + CHR$(34) + "v" + CHR$(34) + "}"
Transfer "GET https /echo", 1, good$ + "/echo", ""
Transfer "POST http /echo", 0, plain$ + "/echo", "{}"
Transfer "GET http /echo", 1, plain$ + "/echo", ""
Transfer "GET https /chunked", 1, good$ + "/chunked", ""
Transfer "GET http /chunked", 1, plain$ + "/chunked", ""
Transfer "GET https /closedelim", 1, good$ + "/closedelim", ""
Transfer "GET http /closedelim", 1, plain$ + "/closedelim", ""
Transfer "GET https /redirect/3, not followed", 1, good$ + "/redirect/3", ""
Transfer "GET https /redirect/30, not followed", 1, good$ + "/redirect/30", ""
Transfer "GET https /redirect/31, not followed", 1, good$ + "/redirect/31", ""
Transfer "GET http to https /to-https/2, not followed", 1, plain$ + "/to-https/2", ""
Transfer "POST http /redirect/1, not followed", 0, plain$ + "/redirect/1", "{}"
Transfer "GET https /empty (52)", 1, good$ + "/empty", ""
Transfer "GET http /empty (52)", 1, plain$ + "/empty", ""
Transfer "GET https /truncated", 1, good$ + "/truncated", ""
Transfer "POST https /slow/6000 (28)", 0, good$ + "/slow/6000", "{}"
Transfer "GET https untrusted CA (60)", 1, untrusted$ + "/get_ok", ""
Transfer "POST https untrusted CA (60)", 0, untrusted$ + "/fast", "{}"
Transfer "GET https name mismatch (60)", 1, mismatch$ + "/get_ok", ""
Transfer "GET https expired (60)", 1, expired$ + "/get_ok", ""
Transfer "GET https to a plain port (35)", 1, "https://127.0.0.1:" + p$(1) + "/get_ok", ""
Transfer "GET https closed port (7)", 1, "https://127.0.0.1:" + closed$ + "/get_ok", ""
Transfer "GET http closed port (7)", 1, "http://127.0.0.1:" + closed$ + "/get_ok", ""
Transfer "GET unresolved host (6)", 1, "https://nosuch.invalid/get_ok", ""
Transfer "POST unresolved host (6)", 0, "http://nosuch.invalid/fast", "{}"
SYSTEM

' GETs of url$ until the CURLcode is want&, at most 12 times (each ends at the GET's own 10 s limit);
' a CURLcode that never comes ends the program with status 1, so a broken path fails here by name
SUB WarmUp (label$, url$, want AS LONG)
    DIM e AS _OFFSET, r AS LONG, n AS LONG, k$, t AS DOUBLE, tries AS LONG, got AS LONG
    k$ = "mock-key"
    got = -1
    DO WHILE tries < 12 AND got <> want
        tries = tries + 1
        e = http_curl_init%&
        r = http_get_setup&(e, multiH, url$, LEN(url$), k$, LEN(k$))
        t = TIMER
        DO
            http_multi_perform multiH, n
            IF n = 0 THEN EXIT DO
            _DELAY 0.005
        LOOP UNTIL TIMER - t > 15
        got = http_last_curlcode&(multiH)
        http_multi_remove multiH, e
        http_curl_cleanup e
        http_cleanup_slist
    LOOP
    IF got <> want THEN
        PRINT "warm-up FAILED: "; label$; ": curlcode"; got; "after"; tries; "attempts, wanted"; want
        SYSTEM 1
    END IF
END SUB

SUB Transfer (label$, isGet AS INTEGER, url$, body$)
    DIM e AS _OFFSET, r AS LONG, n AS LONG, k$, t AS DOUBLE, s$
    PRINT "--- "; label$
    e = http_curl_init%&
    k$ = "mock-key"
    IF isGet THEN
        r = http_get_setup&(e, multiH, url$, LEN(url$), k$, LEN(k$))
    ELSE
        r = http_post_setup&(e, multiH, url$, LEN(url$), k$, LEN(k$), body$, LEN(body$))
    END IF
    PRINT "setup"; r
    t = TIMER
    DO
        http_multi_perform multiH, n
        IF n = 0 THEN EXIT DO
        _DELAY 0.005
    LOOP UNTIL TIMER - t > 15
    PRINT "running"; n
    PRINT "curlcode"; http_last_curlcode&(multiH)
    PRINT "curlcode again"; http_last_curlcode&(multiH)
    PRINT "status"; http_response_code&(e)
    PRINT "body len"; http_resp_body_len&
    IF http_resp_body_len& > 0 THEN
        s$ = SPACE$(http_resp_body_len&)
        http_get_body s$, http_resp_body_len&
        PRINT "body "; Shown$(s$)
        s$ = SPACE$(4)
        http_get_body s$, 3
        PRINT "body 3 "; Shown$(s$)
    END IF
    PRINT "hdrs len"; http_resp_hdrs_len&
    IF http_resp_hdrs_len& > 0 THEN
        s$ = SPACE$(http_resp_hdrs_len&)
        http_get_hdrs s$, http_resp_hdrs_len&
        PRINT "hdrs "; Shown$(s$)
    END IF
    http_multi_remove multiH, e
    http_curl_cleanup e
    http_cleanup_slist
    PRINT "body len after cleanup"; http_resp_body_len&
END SUB

' control characters as <n>, so CR, LF and NUL show
FUNCTION Shown$ (s$)
    DIM i AS LONG, o$, ch AS LONG
    FOR i = 1 TO LEN(s$)
        ch = ASC(s$, i)
        IF ch < 32 OR ch > 126 THEN o$ = o$ + "<" + LTRIM$(STR$(ch)) + ">" ELSE o$ = o$ + CHR$(ch)
    NEXT
    Shown$ = "[" + o$ + "]"
END FUNCTION

' never called: makes qb64pe link libcurl, as httpForceLink in SSS's http.bas
SUB ForceLink
    DIM x AS LONG
    x = _OPENCLIENT("TCP:localhost:0")
    CLOSE x
END SUB
