' host handshake: graphics GET and PUT, PALETTE USING, FIELD and _WAVE with an element of an array that a FUNCTION of the same statement has resized; qb64pe uses freed memory there (docs/adr/1822-element-address-last.md; the check that matters is the run with --sanitize address,undefined)
$CONSOLE:ONLY
DEFLNG A-Z
DIM SHARED how, lg$, im, m AS _MEM
REDIM SHARED a(300) AS LONG, g(300) AS LONG, p(300) AS LONG, s(300) AS STRING
DIM w(31) AS _BYTE
ON ERROR GOTO h
OPEN "elem_ref_gfx.rnd" FOR RANDOM AS #1 LEN = 8
CLOSE #1: OPEN "elem_ref_gfx.rnd" FOR BINARY AS #1: k$ = "abcdefgh": PUT #1, 1, k$: CLOSE #1
OPEN "elem_ref_gfx.rnd" FOR RANDOM AS #1 LEN = 8
im = _NEWIMAGE(16, 16, 256): _DEST im: _SOURCE im
FOR how = 1 TO 3
    CALL pr("how" + STR$(how))
    CALL fill: GET (0, 0)-(3, 3), a(f(5)): CALL show("GET (0, 0)-(3, 3), a(f(5))")
    CALL fill: GET (0, 0)-(3, 3), a(f(5)), 1: CALL show("GET (0, 0)-(3, 3), a(f(5)), 1")
    CALL fill: PUT (4, 4), g(f(0)), PSET: CALL show("PUT (4, 4), g(f(0)), PSET")
    CALL fill: PUT (8, 4), g(f(0)), _CLIP PSET, 1: CALL show("PUT (8, 4), g(f(0)), _CLIP PSET, 1")
    CALL fill: PALETTE USING p(f(1)): CALL show("PALETTE USING p(f(1))")
    CALL fill: FIELD #1, 4 AS k$, 3 AS s(f(2)): GET #1, 1: CALL show("FIELD #1, 4 AS k$, 3 AS s(f(2)): GET #1, 1")
    CALL fill: _WAVE f(1), w(), f(16): CALL show("_WAVE")
NEXT
SYSTEM
h: CALL pr("error" + STR$(ERR)): RESUME NEXT
SUB fill
    REDIM a(300) AS LONG, g(300) AS LONG, p(300) AS LONG, s(300) AS STRING
    CLS
    FOR y = 0 TO 3: FOR x = 0 TO 3: PSET (x, y), y * 4 + x + 1: NEXT: NEXT
    GET (0, 0)-(3, 3), g(0)
    FOR i = 0 TO 300: p(i) = i * 2: s(i) = "s" + STR$(i): NEXT
    lg$ = ""
END SUB
SUB show (l$)
    CALL pr(l$ + "" + STR$(a(5)) + STR$(a(6)) + STR$(POINT(4, 4)) + STR$(POINT(7, 7)) + STR$(POINT(9, 5)) + STR$(_PALETTECOLOR(3, im)) + " " + s(1) + "," + s(2))
END SUB
SUB pr (l$)
    _DEST _CONSOLE: PRINT l$: _DEST im
END SUB
SUB resize
    SELECT CASE how
        CASE 1: REDIM _PRESERVE a(400) AS LONG, g(400) AS LONG, p(400) AS LONG, s(400) AS STRING
        CASE 2: REDIM _PRESERVE a(100) AS LONG, g(100) AS LONG, p(100) AS LONG, s(100) AS STRING
        CASE 3: REDIM a(400) AS LONG, g(400) AS LONG, p(400) AS LONG, s(400) AS STRING
    END SELECT
END SUB
FUNCTION f (n)
    lg$ = lg$ + STR$(n): CALL resize
    f = n
END FUNCTION
