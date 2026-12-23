' expect: qbrt: not implemented: curl_qb64 curl_multi_perform (no network on this backend)
' requires: no-http
$CONSOLE:ONLY
DECLARE LIBRARY "curl_qb64"
    FUNCTION multi_init%& ALIAS "curl_multi_init"
    SUB multi_perform ALIAS "curl_multi_perform" (BYVAL m%&, n AS LONG)
END DECLARE
DIM n AS LONG
multi_perform multi_init, n
