' http_keepalive.bas -- two POSTs through curl_qb64, one with a small body and one
' over 64 KiB; scripts/web-test.mjs --check keepalive reads the init each was
' sent with (docs/adr/1067-*.md). Only the browser build runs it.
' usage: http_keepalive http://127.0.0.1:PORT
$CONSOLE:ONLY
OPTION _EXPLICIT

DECLARE LIBRARY "curl_qb64"
    FUNCTION http_curl_init%& ALIAS "curl_easy_init"
    SUB http_curl_cleanup ALIAS "curl_easy_cleanup" (BYVAL httpH%&)
    FUNCTION http_multi_init%& ALIAS "curl_multi_init"
    SUB http_multi_perform ALIAS "curl_multi_perform" (BYVAL httpM%&, httpN AS LONG)
    SUB http_multi_remove ALIAS "curl_multi_remove_handle" (BYVAL httpM%&, BYVAL httpH%&)
    FUNCTION http_post_setup& ALIAS "qb64_http_post" (BYVAL httpEH%&, BYVAL httpMH%&, httpUrl AS STRING, BYVAL httpUrlLen AS LONG, httpKey AS STRING, BYVAL httpKeyLen AS LONG, httpBody AS STRING, BYVAL httpBodyLen AS LONG)
    SUB http_cleanup_slist ALIAS "qb64_http_cleanup_slist"
END DECLARE

DIM SHARED multiH AS _OFFSET
multiH = http_multi_init%&
Post "small", "{" + CHR$(34) + "a" + CHR$(34) + ":1}"
Post "large", STRING$(100000, "x")
SYSTEM

SUB Post (label$, body$)
    DIM e AS _OFFSET, n AS LONG, k$, u$, t AS DOUBLE
    e = http_curl_init%&
    k$ = "mock-key"
    u$ = COMMAND$ + "/fast"
    PRINT label$; " setup"; http_post_setup&(e, multiH, u$, LEN(u$), k$, LEN(k$), body$, LEN(body$))
    t = TIMER
    DO
        http_multi_perform multiH, n
        IF n = 0 THEN EXIT DO
        _DELAY 0.005
    LOOP UNTIL TIMER - t > 15
    http_multi_remove multiH, e
    http_curl_cleanup e
    http_cleanup_slist
END SUB
