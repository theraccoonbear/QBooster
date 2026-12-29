' The order in which qb64pe evaluates two arguments that each make a handle or read the next entry of a directory (docs/adr/1129-operand-evaluation-order.md)
$CONSOLE:ONLY
DEFLNG A-Z
a1 = _NEWIMAGE(11, 5, 32): a2 = _NEWIMAGE(22, 6, 32)
_SAVEIMAGE "eval_order_1.png", a1: _SAVEIMAGE "eval_order_2.png", a2
two "newimage", _NEWIMAGE(33, 1, 32), _NEWIMAGE(44, 1, 32)
two "copyimage", _COPYIMAGE(a1), _COPYIMAGE(a2)
two "loadimage", _LOADIMAGE("eval_order_1.png", 32), _LOADIMAGE("eval_order_2.png", 32)
i = _WIDTH(_COPYIMAGE(a1)) * 100 + _COPYIMAGE(a2) - a1: PRINT i
strs _FILES$, _FILES$("eval_order_1*")
_DEST a1: PSET (_COPYIMAGE(a2) - a2, _COPYIMAGE(a2) - a2), &HFFFFFFFF: _DEST _CONSOLE: _SOURCE a1
_DEST a1: LINE (_COPYIMAGE(a2) - _COPYIMAGE(a2), 2)-(5, 2), &HFFFFFFFF: _DEST _CONSOLE
FOR y = 0 TO 4: FOR x = 0 TO 10: PRINT POINT(x, y) AND 1;: NEXT: PRINT: NEXT
SYSTEM
SUB two (n$, x, y)
    PRINT n$; x - y; _WIDTH(x); _WIDTH(y)
END SUB
SUB strs (x$, y$)
    PRINT "["; x$; "] ["; y$; "]"
END SUB
