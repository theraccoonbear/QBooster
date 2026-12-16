' curl_qb64_probe.bas -- the curl_qb64 calls of SSS's src/sys/http.bas, their
' results printed, against SSS's mock server (scripts/sss-http-test.sh builds it
' with qb64pe, next to a copy of SSS's curl_qb64.h, and with qbooster, and the two
' outputs must be the same).
' usage: curl_qb64_probe http://127.0.0.1:PORT CLOSED_PORT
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
DIM base$, closed$, cmd$, sp AS LONG
cmd$ = COMMAND$
sp = INSTR(cmd$, " ")
base$ = LEFT$(cmd$, sp - 1)
closed$ = MID$(cmd$, sp + 1)

multiH = http_multi_init%&
PRINT "multi nonzero"; multiH <> 0

' setup validation: nothing is added to the multi handle
DIM e AS _OFFSET, r AS LONG, u$, k$, b$
e = http_curl_init%&
PRINT "easy nonzero"; e <> 0
u$ = base$ + "/fast": k$ = "mock-key": b$ = "{}"
PRINT "post url 0"; http_post_setup&(e, multiH, u$, 0, k$, LEN(k$), b$, LEN(b$))
PRINT "post key 0"; http_post_setup&(e, multiH, u$, LEN(u$), k$, 0, b$, LEN(b$))
PRINT "post body 0"; http_post_setup&(e, multiH, u$, LEN(u$), k$, LEN(k$), b$, 0)
PRINT "post url 2048"; http_post_setup&(e, multiH, u$, 2048, k$, LEN(k$), b$, LEN(b$))
PRINT "get key 1024"; http_get_setup&(e, multiH, u$, LEN(u$), k$, 1024)
PRINT "get bad multi"; http_get_setup&(e, 0, u$, LEN(u$), k$, LEN(k$))
PRINT "last code, none"; http_last_curlcode&(multiH)
PRINT "status before"; http_response_code&(e)
http_curl_cleanup e

Transfer "POST /fast", 0, base$ + "/fast", "{" + CHR$(34) + "a" + CHR$(34) + ":1}"
Transfer "POST /fail", 0, base$ + "/fail", "{}"
Transfer "POST /nothing", 0, base$ + "/nothing", "{}"
Transfer "GET /get_ok", 1, base$ + "/get_ok", ""
Transfer "GET /missing", 1, base$ + "/missing", ""
Transfer "POST closed port", 0, "http://127.0.0.1:" + closed$ + "/fast", "{}"
Transfer "GET bad scheme", 1, "nosuch://127.0.0.1/", ""

' a second setup of a handle already added
e = http_curl_init%&
u$ = base$ + "/fast"
PRINT "add"; http_post_setup&(e, multiH, u$, LEN(u$), k$, LEN(k$), b$, LEN(b$))
PRINT "add again"; http_post_setup&(e, multiH, u$, LEN(u$), k$, LEN(k$), b$, LEN(b$))
http_multi_remove multiH, e
PRINT "last code after remove"; http_last_curlcode&(multiH)
http_curl_cleanup e

DIM c AS LONG, s$
FOR c = -1 TO 100
    s$ = SPACE$(80)
    http_curl_error_str c, s$, 80
    PRINT c; Shown$(s$)
NEXT
s$ = SPACE$(10)
http_curl_error_str 7, s$, 6
PRINT "short"; Shown$(s$)
SYSTEM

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
