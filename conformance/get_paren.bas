' GET # into a variable in parentheses reads into the variable, as without them: every type, RANDOM and BINARY
$CONSOLE:ONLY
TYPE Rec
    n AS INTEGER
    s AS STRING * 3
    d AS DOUBLE
END TYPE
DIM w AS Rec, r AS Rec, ra(2) AS Rec
w.n = 7: w.s = "abc": w.d = 1.5
DIM bb AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER
DIM l AS LONG, ul AS _UNSIGNED LONG, q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64
DIM sg AS SINGLE, db AS DOUBLE, fs AS STRING * 4, vs AS STRING
DIM ea(3) AS INTEGER, es(2) AS STRING, ef(2) AS STRING * 2
FOR pass = 1 TO 2
    IF pass = 1 THEN
        OPEN "gparen.dat" FOR RANDOM AS #1 LEN = 16
        PRINT "RANDOM"
    ELSE
        OPEN "gparen.dat" FOR BINARY AS #1
        PRINT "BINARY"
    END IF
    bb = -5: PUT #1, , bb
    ub = 250: PUT #1, , ub
    i = -300: PUT #1, , i
    ui = 60000: PUT #1, , ui
    l = -70000: PUT #1, , l
    ul = 4000000000: PUT #1, , ul
    q = -5000000000: PUT #1, , q
    uq = 123456789012: PUT #1, , uq
    sg = 2.5: PUT #1, , sg
    db = -0.125: PUT #1, , db
    fs = "wxyz": PUT #1, , fs
    vs = "hello": PUT #1, , vs
    ea(2) = 321: PUT #1, , ea(2)
    es(1) = "es1": PUT #1, , es(1)
    ef(2) = "ef": PUT #1, , ef(2)
    p16 = SEEK(1): PUT #1, , w
    ra(1) = w: PUT #1, , ra(1)
    SEEK #1, 1
    bb = 0: ub = 0: i = 0: ui = 0: l = 0: ul = 0: q = 0: uq = 0: sg = 0: db = 0
    fs = "": vs = SPACE$(5): ea(2) = 0: es(1) = SPACE$(3): ef(2) = "": ra(1).n = 0: ra(1).s = ""
    GET #1, , (bb): PRINT bb
    GET #1, , (ub): PRINT ub
    GET #1, , (i): PRINT i
    GET #1, , (ui): PRINT ui
    GET #1, , (l): PRINT l
    GET #1, , (ul): PRINT ul
    GET #1, , (q): PRINT q
    GET #1, , (uq): PRINT uq
    GET #1, , (sg): PRINT sg
    GET #1, , (db): PRINT db
    GET #1, , (fs): PRINT "["; fs; "]"
    GET #1, , (vs): PRINT "["; vs; "]"
    GET #1, , (ea(2)): PRINT ea(2)
    GET #1, , (es(1)): PRINT "["; es(1); "]"
    GET #1, , (ef(2)): PRINT "["; ef(2); "]"
    SEEK #1, p16: GET #1, , ((r.n)): PRINT r.n
    SEEK #1, p16
    GET #1, , (r): PRINT r.n; "["; r.s; "]"; r.d
    GET #1, , (ra(1)): PRINT ra(1).n; "["; ra(1).s; "]"; ra(1).d
    SEEK #1, p16: GET #1, , (r.n): PRINT r.n
    SEEK #1, p16: GET #1, , (r.s): PRINT "["; r.s; "]"
    PRINT LOF(1); LOC(1); SEEK(1)
    CLOSE #1
    KILL "gparen.dat"
NEXT
SYSTEM
