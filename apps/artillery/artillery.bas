' HOVERLOB: two hovercraft lob plasma orbs at each other across procedurally
' generated hills. An original game of this project (docs/adr/1638-*.md).
'
' Keys: Left raises and Right lowers the barrel, Up/Down change the power,
' PgUp/PgDn change it by 5, Space or Enter fires, Esc quits.
' Arguments: --seed N (fixed generator), --to N (hits to win, default 3),
' --replay FILE (scripted keys by poll number, see ReadReplay).

CONST SW = 320, SH = 200
CONST BARTOP = 184
CONST GRAV = .04, KPOW = .05, KWIND = .004
CONST PI = 3.14159265
CONST BLAST = 20, CRATER = 16
CONST TERRAIN1 = 32, TERRAIN2 = 36

DIM SHARED h%(0 TO SW - 1)
DIM SHARED cx%(1 TO 2), cy%(1 TO 2), ang%(1 TO 2), pwr%(1 TO 2), score%(1 TO 2), alive%(1 TO 2)
DIM SHARED starx%(1 TO 40), stary%(1 TO 40)
DIM SHARED orb%(0 TO 20)
DIM SHARED wind%, turn%, toWin%, frame&, active%
DIM SHARED rpOn%, rpMax&, rpEvery&, rpN%, rpF&(1 TO 400), rpK$(1 TO 400)
DIM SHARED notes$(0 TO 3)

DATA "T160 O3 L8 C E G >C <G E", "T200 O4 L16 C E G >C E G >C", "T120 O2 L4 G E C", "T150 O3 L8 C G >C E D"
DIM SHARED args$
DIM seed&, seeded%, rpFile$
toWin% = 3
args$ = COMMAND$
seeded% = ArgNum%("--seed", seed&)
IF ArgNum%("--to", toWin&) THEN toWin% = toWin&
rpFile$ = ArgStr$("--replay")
IF seeded% THEN RANDOMIZE seed& ELSE RANDOMIZE TIMER
IF LEN(rpFile$) > 0 THEN ReadReplay rpFile$
FOR i% = 0 TO 3: READ notes$(i%): NEXT

SCREEN 13
SetPalette
MakeOrb
Title
DO
    score%(1) = 0: score%(2) = 0
    round% = 0
    DO
        round% = round% + 1
        NewRound
        turn% = 1 + (round% + 1) MOD 2
        PlayRound
    LOOP UNTIL score%(1) >= toWin% OR score%(2) >= toWin%
    WinScreen
LOOP

SUB Quit
    SCREEN 0
    SYSTEM
END SUB

' True when the option is there; its number goes to value.
FUNCTION ArgNum% (name$, value&)
    p% = INSTR(args$ + " ", name$ + " ")
    IF p% = 0 THEN ArgNum% = 0: EXIT FUNCTION
    value& = VAL(MID$(args$, p% + LEN(name$) + 1))
    ArgNum% = -1
END FUNCTION

FUNCTION ArgStr$ (name$)
    p% = INSTR(args$ + " ", name$ + " ")
    IF p% = 0 THEN ArgStr$ = "": EXIT FUNCTION
    r$ = LTRIM$(MID$(args$, p% + LEN(name$) + 1))
    q% = INSTR(r$, " ")
    IF q% > 0 THEN r$ = LEFT$(r$, q% - 1)
    ArgStr$ = r$
END FUNCTION

' Replay file, one directive per line: "max N" (save final.png after poll N and
' end), "every K" (save fNNNNN.png at every Kth poll), "key CALL TOKEN" (poll
' number CALL returns TOKEN; TOKEN is esc, space, enter, up, down, left, right,
' pgup, pgdn or the character itself).
SUB ReadReplay (file$)
    rpOn% = -1
    OPEN file$ FOR INPUT AS #1
    DO WHILE NOT EOF(1)
        LINE INPUT #1, l$
        l$ = LTRIM$(RTRIM$(l$))
        sp% = INSTR(l$, " ")
        IF sp% > 0 THEN
            cmd$ = LEFT$(l$, sp% - 1)
            rest$ = MID$(l$, sp% + 1)
            SELECT CASE cmd$
                CASE "max": rpMax& = VAL(rest$)
                CASE "every": rpEvery& = VAL(rest$)
                CASE "key"
                    sp% = INSTR(rest$, " ")
                    rpN% = rpN% + 1
                    rpF&(rpN%) = VAL(LEFT$(rest$, sp% - 1))
                    rpK$(rpN%) = TokenKey$(MID$(rest$, sp% + 1))
            END SELECT
        END IF
    LOOP
    CLOSE #1
END SUB

FUNCTION TokenKey$ (t$)
    SELECT CASE t$
        CASE "esc": TokenKey$ = CHR$(27)
        CASE "space": TokenKey$ = " "
        CASE "enter": TokenKey$ = CHR$(13)
        CASE "up": TokenKey$ = CHR$(0) + "H"
        CASE "down": TokenKey$ = CHR$(0) + "P"
        CASE "left": TokenKey$ = CHR$(0) + "K"
        CASE "right": TokenKey$ = CHR$(0) + "M"
        CASE "pgup": TokenKey$ = CHR$(0) + "I"
        CASE "pgdn": TokenKey$ = CHR$(0) + "Q"
        CASE ELSE: TokenKey$ = t$
    END SELECT
END FUNCTION

' The one place the game waits for a frame and reads the keyboard. A replay
' counts polls instead of reading the clock, so it runs the same however fast.
FUNCTION NextKey$
    frame& = frame& + 1
    _DISPLAY
    IF rpOn% THEN
        k$ = ""
        FOR i% = 1 TO rpN%
            IF rpF&(i%) = frame& THEN k$ = rpK$(i%)
        NEXT
        IF rpEvery& > 0 THEN
            IF frame& MOD rpEvery& = 0 THEN _SAVEIMAGE "f" + RIGHT$("00000" + Num$(frame&), 5) + ".png"
        END IF
        IF rpMax& > 0 AND frame& >= rpMax& THEN
            _SAVEIMAGE "final.png"
            SYSTEM
        END IF
    ELSE
        _LIMIT 60
        k$ = INKEY$
    END IF
    NextKey$ = k$
END FUNCTION

' Wait n frames; Esc quits.
SUB Hold (n%)
    FOR i% = 1 TO n%
        IF NextKey$ = CHR$(27) THEN Quit
    NEXT
END SUB

SUB SetPalette
    ' 16 sky bands, dusk indigo at the top to ember at the horizon
    FOR i% = 0 TO 15
        PALETTE 16 + i%, (6 + i% * 54 \ 15) + 256 * (4 + i% * 28 \ 15) + 65536 * (26 - i% * 8 \ 15)
    NEXT
    ' hills: grass, then earth growing darker
    PALETTE 32, 14 + 256 * 50 + 65536 * 18
    PALETTE 33, 36 + 256 * 26 + 65536 * 14
    PALETTE 34, 30 + 256 * 21 + 65536 * 12
    PALETTE 35, 24 + 256 * 16 + 65536 * 10
    PALETTE 36, 18 + 256 * 12 + 65536 * 8
    ' craft: teal and amber
    PALETTE 40, 4 + 256 * 40 + 65536 * 46
    PALETTE 41, 10 + 256 * 24 + 65536 * 30
    PALETTE 42, 40 + 256 * 60 + 65536 * 63
    PALETTE 43, 60 + 256 * 40 + 65536 * 6
    PALETTE 44, 40 + 256 * 20 + 65536 * 4
    PALETTE 45, 63 + 256 * 58 + 65536 * 34
    ' blast
    PALETTE 46, 63 + 256 * 30 + 65536 * 4
    PALETTE 47, 63 + 256 * 52 + 65536 * 20
    PALETTE 48, 50 + 256 * 56 + 65536 * 63
END SUB

' The orb sprite for GET and PUT: a 5 x 5 disc drawn in a corner.
SUB MakeOrb
    CLS
    CIRCLE (2, 2), 2, 48
    PAINT (2, 2), 48, 48
    PSET (2, 2), 15
    GET (0, 0)-(4, 4), orb%
    CLS
END SUB

FUNCTION Clamp% (v%, lo%, hi%)
    IF v% < lo% THEN v% = lo%
    IF v% > hi% THEN v% = hi%
    Clamp% = v%
END FUNCTION

SUB NewRound
    f1! = .02 + RND * .025: f2! = .05 + RND * .04: f3! = .1 + RND * .1
    p1! = RND * 6.28: p2! = RND * 6.28: p3! = RND * 6.28
    FOR x% = 0 TO SW - 1
        v! = 128 + 22 * SIN(x% * f1! + p1!) + 12 * SIN(x% * f2! + p2!) + 6 * SIN(x% * f3! + p3!)
        h%(x%) = Clamp%(INT(v!), 96, 165)
    NEXT
    cx%(1) = 30 + INT(RND * 40)
    cx%(2) = 250 + INT(RND * 40)
    FOR p% = 1 TO 2
        level% = h%(cx%(p%))
        FOR x% = cx%(p%) - 30 TO cx%(p%) + 30
            dx% = ABS(x% - cx%(p%))
            IF dx% <= 12 THEN
                h%(x%) = level%
            ELSE
                h%(x%) = level% + (h%(x%) - level%) * (dx% - 12) \ 18
            END IF
        NEXT
        alive%(p%) = -1
        ang%(p%) = 45
        pwr%(p%) = 50
    NEXT
    FOR i% = 1 TO 40
        starx%(i%) = INT(RND * SW)
        stary%(i%) = 18 + INT(RND * 60)
    NEXT
    wind% = INT(RND * 13) - 6
    SettleCraft 0
    active% = 0
END SUB

' Put each craft above the highest ground under it. With animate set, a craft
' that has lost its ground falls to the new level frame by frame.
SUB SettleCraft (animate%)
    DO
        moved% = 0
        FOR p% = 1 TO 2
            top% = SH
            FOR x% = cx%(p%) - 7 TO cx%(p%) + 7
                IF h%(x%) < top% THEN top% = h%(x%)
            NEXT
            want% = top% - 8
            IF cy%(p%) = 0 OR animate% = 0 THEN
                cy%(p%) = want%
            ELSEIF cy%(p%) < want% THEN
                cy%(p%) = cy%(p%) + 3
                IF cy%(p%) > want% THEN cy%(p%) = want%
                moved% = -1
            ELSEIF cy%(p%) > want% THEN
                cy%(p%) = want%
            END IF
        NEXT
        IF moved% THEN
            DrawScene
            IF NextKey$ = CHR$(27) THEN Quit
        END IF
    LOOP WHILE moved%
END SUB

SUB DrawColumn (x%)
    top% = h%(x%)
    FOR b% = 0 TO 15
        y1% = b% * 13
        y2% = y1% + 12
        IF b% = 15 THEN y2% = SH - 1
        IF y1% < top% THEN
            IF y2% >= top% THEN y2% = top% - 1
            LINE (x%, y1%)-(x%, y2%), 16 + b%
        END IF
    NEXT
    LINE (x%, top%)-(x%, top% + 1), TERRAIN1
    FOR k% = 0 TO 3
        y1% = top% + 2 + k% * 20
        y2% = y1% + 19
        IF k% = 3 OR y2% > SH - 1 THEN y2% = SH - 1
        IF y1% <= SH - 1 THEN LINE (x%, y1%)-(x%, y2%), TERRAIN1 + 1 + k%
    NEXT
END SUB

SUB DrawScene
    FOR x% = 0 TO SW - 1
        DrawColumn x%
    NEXT
    CIRCLE (255, 46), 15, 46
    PAINT (255, 46), 47, 46
    FOR i% = 1 TO 40
        PSET (starx%(i%), stary%(i%)), 15 - (i% MOD 3)
    NEXT
    FOR p% = 1 TO 2
        IF alive%(p%) THEN DrawCraft p%
    NEXT
    DrawSock
    DrawHud
END SUB

' Hull with a dome, side fins and a barrel; the craft facing right is player 1.
SUB DrawCraft (p%)
    c% = 40 + (p% - 1) * 3
    x% = cx%(p%): y% = cy%(p%)
    CIRCLE (x%, y%), 9, c%, , , .35
    PAINT (x%, y%), c% + 1, c%
    CIRCLE (x%, y% - 2), 4, c%, 0, PI
    LINE (x% - 4, y% - 2)-(x% + 4, y% - 2), c%
    PAINT (x%, y% - 4), c% + 2, c%
    DRAW "C" + Num$(c%) + " BM" + Num$(x% - 10) + "," + Num$(y%) + " U5 R3 D2"
    DRAW "C" + Num$(c%) + " BM" + Num$(x% + 10) + "," + Num$(y%) + " U5 L3 D2"
    d% = 1
    IF p% = 2 THEN d% = -1
    a! = ang%(p%) * PI / 180
    bx% = x% + d% * COS(a!) * 12
    by% = y% - 3 - SIN(a!) * 12
    LINE (x%, y% - 3)-(bx%, by%), c% + 2
    LINE (x%, y% - 2)-(bx%, by% + 1), c% + 2
    IF p% = active% AND (frame& \ 20) MOD 2 = 0 THEN
        DRAW "C14 BM" + Num$(x%) + "," + Num$(y% - 22) + " D4 L3 E3 F3"
    END IF
END SUB

' The wind sock on its pole: stripes stream towards the way the wind blows.
SUB DrawSock
    LINE (160, 18)-(160, 50), 7
    CIRCLE (160, 17), 2, 7
    n% = 1 + ABS(wind%) \ 2
    d% = 1
    IF wind% < 0 THEN d% = -1
    IF wind% = 0 THEN
        DRAW "C12 BM158,19 D10 R4 U10 L4"
        PAINT (160, 24), 12, 12
        EXIT SUB
    END IF
    FOR i% = 0 TO n% - 1
        c% = 12
        IF i% MOD 2 = 1 THEN c% = 15
        x0% = 160 + d% * i% * 6
        y0% = 19 + (6 - n%) * i% \ 2
        IF d% = 1 THEN
            DRAW "C" + Num$(c%) + " BM" + Num$(x0%) + "," + Num$(y0%) + " R6 D4 L6 U4"
            PAINT (x0% + 3, y0% + 2), c%, c%
        ELSE
            DRAW "C" + Num$(c%) + " BM" + Num$(x0%) + "," + Num$(y0%) + " L6 D4 R6 U4"
            PAINT (x0% - 3, y0% + 2), c%, c%
        END IF
    NEXT
END SUB

SUB DrawHud
    LINE (0, 0)-(SW - 1, 15), 0, BF
    LINE (0, BARTOP)-(SW - 1, SH - 1), 0, BF
    COLOR 40
    LOCATE 1, 1: PRINT "P1"; score%(1);
    COLOR 43
    LOCATE 1, 36: PRINT "P2"; score%(2);
    COLOR 15
    LOCATE 1, 14: PRINT "FIRST TO"; toWin%;
    COLOR 14
    LOCATE 2, 14: PRINT "WIND "; wind%;
    IF active% > 0 THEN
        COLOR 40 + (active% - 1) * 3
        LOCATE 24, 2: PRINT "P" + Num$(active%);
        COLOR 15
        PRINT "  ANGLE"; ang%(active%); "  POWER"; pwr%(active%);
    END IF
    COLOR 15
END SUB

SUB Title
    NewRound
    DrawScene
    LINE (44, 52)-(276, 142), 0, BF
    LINE (44, 52)-(276, 142), 14, B
    COLOR 14
    LOCATE 8, 17: PRINT "HOVERLOB";
    COLOR 15
    LOCATE 10, 10: PRINT "TWO CRAFT, ONE VALLEY";
    LOCATE 12, 9: PRINT "LEFT RIGHT: BARREL";
    LOCATE 13, 9: PRINT "UP DOWN: POWER";
    LOCATE 14, 9: PRINT "PGUP PGDN: POWER BY FIVE";
    LOCATE 15, 9: PRINT "SPACE: FIRE   ESC: QUIT";
    COLOR 12
    LOCATE 17, 10: PRINT "PRESS SPACE TO START";
    COLOR 15
    PLAY notes$(0)
    DO
        k$ = NextKey$
        IF k$ = CHR$(27) THEN Quit
    LOOP UNTIL k$ = " " OR k$ = CHR$(13)
END SUB

SUB PlayRound
    DO
        active% = turn%
        DrawScene
        Aim
        res% = Fly%(ex%, ey%)
        v1% = 0: v2% = 0
        IF res% > 0 THEN
            Explode ex%, ey%, BLAST
            Carve ex%, ey%
            DrawScene
            FOR p% = 1 TO 2
                dx% = cx%(p%) - ex%: dy% = cy%(p%) - ey%
                IF dx% * dx% + dy% * dy% <= (BLAST + 2) * (BLAST + 2) THEN
                    IF p% = 1 THEN v1% = -1 ELSE v2% = -1
                END IF
            NEXT
        END IF
        IF v1% OR v2% THEN
            FOR p% = 1 TO 2
                IF (p% = 1 AND v1%) OR (p% = 2 AND v2%) THEN
                    alive%(p%) = 0
                    score%(3 - p%) = score%(3 - p%) + 1
                    Explode cx%(p%), cy%(p%), BLAST + 12
                END IF
            NEXT
            active% = 0
            DrawScene
            Banner
            Hold 60
            EXIT SUB
        END IF
        active% = 0
        SettleCraft -1
        turn% = 3 - turn%
        wind% = Clamp%(wind% + INT(RND * 5) - 2, -9, 9)
    LOOP
END SUB

SUB Banner
    LINE (60, 88)-(260, 112), 0, BF
    LINE (60, 88)-(260, 112), 14, B
    COLOR 14
    IF alive%(1) AND NOT alive%(2) THEN
        LOCATE 12, 11: PRINT "P1 SCORES THE ROUND";
    ELSEIF alive%(2) AND NOT alive%(1) THEN
        LOCATE 12, 11: PRINT "P2 SCORES THE ROUND";
    ELSE
        LOCATE 12, 10: PRINT "DOUBLE HIT: BOTH SCORE";
    END IF
    COLOR 15
END SUB

' Read keys until the player fires; Esc quits.
SUB Aim
    p% = active%
    dirty% = -1
    DO
        k$ = NextKey$
        SELECT CASE k$
            CASE CHR$(0) + "K": ang%(p%) = Clamp%(ang%(p%) + 1, 5, 85): dirty% = -1
            CASE CHR$(0) + "M": ang%(p%) = Clamp%(ang%(p%) - 1, 5, 85): dirty% = -1
            CASE CHR$(0) + "H": pwr%(p%) = Clamp%(pwr%(p%) + 1, 10, 100): dirty% = -1
            CASE CHR$(0) + "P": pwr%(p%) = Clamp%(pwr%(p%) - 1, 10, 100): dirty% = -1
            CASE CHR$(0) + "I": pwr%(p%) = Clamp%(pwr%(p%) + 5, 10, 100): dirty% = -1
            CASE CHR$(0) + "Q": pwr%(p%) = Clamp%(pwr%(p%) - 5, 10, 100): dirty% = -1
            CASE CHR$(27): Quit
        END SELECT
        IF frame& MOD 20 = 0 THEN dirty% = -1
        IF dirty% THEN
            DrawScene
            AimGuide p%
            dirty% = 0
        END IF
    LOOP UNTIL k$ = " " OR k$ = CHR$(13)
END SUB

' The dotted guide shows the barrel's direction, its length growing with power.
SUB AimGuide (p%)
    d% = 1
    IF p% = 2 THEN d% = -1
    a! = ang%(p%) * PI / 180
    x1% = cx%(p%) + d% * COS(a!) * 14
    y1% = cy%(p%) - 3 - SIN(a!) * 14
    x2% = cx%(p%) + d% * COS(a!) * (14 + pwr%(p%) * .4)
    y2% = cy%(p%) - 3 - SIN(a!) * (14 + pwr%(p%) * .4)
    LINE (x1%, y1%)-(x2%, y2%), 14, , &HCCCC
END SUB

' Flies one orb. Returns 0 when it leaves the field, 1 when it lands on
' terrain and 2 when it meets a craft; ex and ey are where it ended.
FUNCTION Fly% (ex%, ey%)
    p% = active%
    d% = 1
    IF p% = 2 THEN d% = -1
    a! = ang%(p%) * PI / 180
    x! = cx%(p%) + d% * COS(a!) * 13
    y! = cy%(p%) - 3 - SIN(a!) * 13
    vx! = d% * pwr%(p%) * KPOW * COS(a!)
    vy! = -pwr%(p%) * KPOW * SIN(a!)
    DrawScene
    SOUND 300, 1
    SOUND 500, 1
    shown% = 0
    res% = 0
    ox% = -99: oy% = -99
    FOR n& = 1 TO 2000
        IF shown% THEN PUT (ox% - 2, oy% - 2), orb%, XOR: shown% = 0
        IF n& MOD 4 = 0 AND oy% > 0 THEN PSET (ox%, oy%), 14
        x! = x! + vx!
        y! = y! + vy!
        vy! = vy! + GRAV
        vx! = vx! + wind% * KWIND
        ox% = INT(x! + .5): oy% = INT(y! + .5)
        IF ox% < 2 OR ox% > SW - 3 OR oy% > SH - 3 THEN
            SOUND 150, 2
            EXIT FOR
        END IF
        IF oy% >= 0 THEN
            c% = POINT(ox%, oy%)
            IF n& > 3 AND c% >= TERRAIN1 AND c% <= TERRAIN2 THEN res% = 1
            FOR q% = 1 TO 2
                IF alive%(q%) AND n& > 3 THEN
                    dx! = (ox% - cx%(q%)) / 10: dy! = (oy% - cy%(q%)) / 6
                    IF dx! * dx! + dy! * dy! < 1 THEN res% = 2
                END IF
            NEXT
            IF res% > 0 THEN EXIT FOR
        END IF
        IF oy% >= 3 THEN PUT (ox% - 2, oy% - 2), orb%, XOR: shown% = -1
        IF NextKey$ = CHR$(27) THEN Quit
    NEXT
    ex% = ox%: ey% = oy%
    Fly% = res%
END FUNCTION

SUB Explode (x%, y%, r%)
    IF r% > BLAST THEN PLAY notes$(2) ELSE PLAY "MF T255 O1 L32 C"
    FOR k% = 2 TO r% STEP 2
        c% = 46 + (k% \ 2) MOD 3
        IF c% = 48 THEN c% = 14
        CIRCLE (x%, y%), k%, c%
        IF x% - k% > 0 AND x% + k% < SW - 1 AND y% - k% > 0 AND y% + k% < SH - 1 THEN
            PAINT (x%, y%), c%, c%
        END IF
        SOUND 500 - k% * 14, .5
        IF NextKey$ = CHR$(27) THEN Quit
    NEXT
    CIRCLE (x%, y%), r% + 2, 15
    IF NextKey$ = CHR$(27) THEN Quit
END SUB

' Dig a bowl in the hills where the blast landed.
SUB Carve (x%, y%)
    FOR i% = -CRATER TO CRATER
        xx% = x% + i%
        IF xx% >= 0 AND xx% < SW THEN
            nh% = y% + INT(SQR(CRATER * CRATER - i% * i%))
            IF nh% > h%(xx%) THEN h%(xx%) = Clamp%(nh%, 0, BARTOP - 6)
        END IF
    NEXT
END SUB

SUB WinScreen
    w% = 1
    IF score%(2) > score%(1) THEN w% = 2
    IF score%(2) = score%(1) THEN w% = 0
    CLS
    FOR i% = 0 TO 15
        LINE (0, i% * 12)-(SW - 1, i% * 12 + 11), 16 + i%, BF
    NEXT
    FOR i% = 0 TO 9
        CIRCLE (160, 100), 20 + i% * 6, 46 + i% MOD 3
    NEXT
    LINE (52, 70)-(268, 150), 0, BF
    LINE (52, 70)-(268, 150), 14, B
    COLOR 14
    IF w% = 0 THEN
        LOCATE 10, 17: PRINT "A DRAW";
    ELSE
        LOCATE 10, 9: PRINT "PLAYER"; w%; "WINS THE VALLEY";
    END IF
    COLOR 15
    LOCATE 12, 17: PRINT score%(1); "TO"; score%(2);
    LOCATE 15, 12: PRINT "ENTER PLAYS AGAIN";
    LOCATE 16, 12: PRINT "ESC LEAVES";
    PLAY notes$(1)
    DO
        k$ = NextKey$
        IF k$ = CHR$(27) THEN Quit
    LOOP UNTIL k$ = CHR$(13)
END SUB

FUNCTION Num$ (v&)
    Num$ = LTRIM$(STR$(v&))
END FUNCTION
