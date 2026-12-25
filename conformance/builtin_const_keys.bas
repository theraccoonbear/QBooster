' _KEY_* constants: every name and value, their _INTEGER64 type, use in CONST, SELECT CASE and comparison
$CONSOLE:ONLY
PRINT "LSHIFT"; _KEY_LSHIFT; "RSHIFT"; _KEY_RSHIFT
PRINT "LCTRL"; _KEY_LCTRL; "RCTRL"; _KEY_RCTRL
PRINT "LALT"; _KEY_LALT; "RALT"; _KEY_RALT
PRINT "LAPPLE"; _KEY_LAPPLE; "RAPPLE"; _KEY_RAPPLE
PRINT "F1"; _KEY_F1; "F2"; _KEY_F2; "F3"; _KEY_F3; "F4"; _KEY_F4
PRINT "F5"; _KEY_F5; "F6"; _KEY_F6; "F7"; _KEY_F7; "F8"; _KEY_F8
PRINT "F9"; _KEY_F9; "F10"; _KEY_F10; "F11"; _KEY_F11; "F12"; _KEY_F12
PRINT "INSERT"; _KEY_INSERT; "DELETE"; _KEY_DELETE
PRINT "HOME"; _KEY_HOME; "END"; _KEY_END
PRINT "PAGEUP"; _KEY_PAGEUP; "PAGEDOWN"; _KEY_PAGEDOWN
PRINT "LEFT"; _KEY_LEFT; "RIGHT"; _KEY_RIGHT; "UP"; _KEY_UP; "DOWN"; _KEY_DOWN
PRINT "BACKSPACE"; _KEY_BACKSPACE; "TAB"; _KEY_TAB; "ENTER"; _KEY_ENTER; "ESC"; _KEY_ESC
PRINT _key_up; _Key_Down; _KEY_UP * 100000000000; _KEY_F12 * 100000000000
CONST up = _KEY_UP, shifts = _KEY_LSHIFT + _KEY_RSHIFT, f1% = _KEY_F1, big& = _KEY_LSHIFT
PRINT up; shifts; f1%; big&
DIM k AS LONG, n AS INTEGER
FOR k = 1 TO 5
    SELECT CASE k * 1000 + 8
        CASE _KEY_BACKSPACE
            PRINT "backspace"
        CASE _KEY_TAB, _KEY_ENTER, _KEY_ESC
            PRINT "tab, enter or esc"
        CASE IS >= _KEY_F1
            PRINT "high"
        CASE ELSE
            PRINT "other"; k * 1000 + 8
    END SELECT
NEXT
FOR n = 8 TO 27
    SELECT CASE n
        CASE _KEY_BACKSPACE
            PRINT "bs";
        CASE _KEY_TAB
            PRINT "tab";
        CASE _KEY_ENTER
            PRINT "enter";
        CASE _KEY_ESC
            PRINT "esc";
    END SELECT
NEXT
PRINT
k = _KEY_F10
IF k > _KEY_F1 AND k < _KEY_F11 THEN PRINT "between"
IF k = _KEY_F10 THEN PRINT "f10"
n = _KEY_ENTER
IF n = 13 THEN PRINT "enter"
PRINT Name$(_KEY_LEFT); Name$(_KEY_RIGHT); Name$(_KEY_UP); Name$(_KEY_DOWN)
SYSTEM

FUNCTION Name$ (code&)
    SELECT CASE code&
        CASE _KEY_LEFT: Name$ = "L"
        CASE _KEY_RIGHT: Name$ = "R"
        CASE _KEY_UP: Name$ = "U"
        CASE _KEY_DOWN: Name$ = "D"
    END SELECT
END FUNCTION
