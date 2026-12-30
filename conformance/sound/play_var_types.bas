' PLAY = with VARPTR$ of every numeric type: _BYTE, INTEGER, LONG, _INTEGER64, SINGLE, DOUBLE, _FLOAT, _OFFSET, the _UNSIGNED ones and _BIT * n (each set just before its PLAY: in qb64pe the ones named by VARPTR$ overlap in memory); the fraction of a float is cut off
$CONSOLE:ONLY
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER, l AS LONG, ul AS _UNSIGNED LONG
DIM q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64, s AS SINGLE, d AS DOUBLE, f AS _FLOAT, o AS _OFFSET, uo AS _UNSIGNED _OFFSET
DIM b7 AS _BIT * 7, u7 AS _UNSIGNED _BIT * 7, b40 AS _BIT * 40, u40 AS _UNSIGNED _BIT * 40
SOUND WAIT
PLAY "MB T200 L16"
b = 40: ub = 41: i = 42: ui = 43: l = 44: ul = 45: q = 46: uq = 47: s = 48.9: d = 49.99: f = 50.5: o = 51: uo = 52
PLAY "N=" + VARPTR$(b) + " N=" + VARPTR$(ub) + " N=" + VARPTR$(i) + " N=" + VARPTR$(ui) + " N=" + VARPTR$(l) + " N=" + VARPTR$(ul)
PLAY "N=" + VARPTR$(q) + " N=" + VARPTR$(uq) + " N=" + VARPTR$(s) + " N=" + VARPTR$(d) + " N=" + VARPTR$(f) + " N=" + VARPTR$(o) + " N=" + VARPTR$(uo)
b7 = 53
PLAY "N=" + VARPTR$(b7)
u7 = 54
PLAY "N=" + VARPTR$(u7)
b40 = 55
PLAY "N=" + VARPTR$(b40)
u40 = 56
PLAY "N=" + VARPTR$(u40)
ub = 200: ui = 60000: b = -5: s = -.9
PLAY "T=" + VARPTR$(ub) + " C D T=" + VARPTR$(ui) + " E F T=" + VARPTR$(b) + " G C=" + VARPTR$(s) + " N=" + VARPTR$(b) + " D"
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
