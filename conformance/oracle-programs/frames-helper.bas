' Scripted keys and frame capture for the instrumented oracle programs (ADR-1629).
' scripts/oracle-programs.sh appends this text to a copy of the program's source,
' after the program's instrument.sed has declared the QB variables below, called QBInit
' and routed the key polls through QBKey$ (and, where a program has a blocking key wait,
' QBWait$). The same text is built by qb64pe and by qbooster.
'
' keys.txt, in the program's directory, has one directive per line:
'   max N          after the Nth QBKey$ call: save final.png and end with SYSTEM
'   every K        save fNNNNN.png at every Kth QBKey$ call
'   key CALL TOKEN QBKey$ returns TOKEN at call number CALL (empty at every other call)
'   wait TOKEN     the next QBWait$ call returns TOKEN (in order); each call saves wNNN.png,
'                  and a call past the last token saves waitend.png and ends with SYSTEM 3
' TOKEN is esc, space, enter, up, down, left, right, f9, f10, or the character itself.
' QBAsk, called before a program's own INPUT or INPUT$, is a call of QBKey$ whose key is dropped; it
' saves aNNN.png and makes the file askN, for which the script that types the answer waits.
' Counting calls instead of reading the clock makes a run the same in any build, however
' it is paced.
'
' Every QBKey$ call also adds a line to poll-hashes.txt: the call's number and a hash of the
' screen (ADR-1839). scripts/oracle-programs.sh compares the lines with those of the qb64pe build.

SUB QBInit
    qbMax& = 0: qbEvery& = 0: qbNK% = 0: qbWN% = 0: qbWI% = 0
    OPEN "keys.txt" FOR INPUT AS #9
    DO WHILE NOT EOF(9)
        LINE INPUT #9, qbl$
        qbl$ = LTRIM$(RTRIM$(qbl$))
        IF LEN(qbl$) > 0 THEN
            qbp1% = INSTR(qbl$, " ")
            qbcmd$ = LEFT$(qbl$, qbp1% - 1)
            qbrest$ = MID$(qbl$, qbp1% + 1)
            IF qbcmd$ = "max" THEN qbMax& = VAL(qbrest$)
            IF qbcmd$ = "every" THEN qbEvery& = VAL(qbrest$)
            IF qbcmd$ = "key" THEN
                qbp2% = INSTR(qbrest$, " ")
                qbNK% = qbNK% + 1
                qbKF&(qbNK%) = VAL(LEFT$(qbrest$, qbp2% - 1))
                qbKV$(qbNK%) = QBTok$(MID$(qbrest$, qbp2% + 1))
            END IF
            IF qbcmd$ = "wait" THEN
                qbWN% = qbWN% + 1
                qbWK$(qbWN%) = QBTok$(qbrest$)
            END IF
        END IF
    LOOP
    CLOSE #9
END SUB

FUNCTION QBTok$ (qbt$)
    SELECT CASE qbt$
        CASE "esc": QBTok$ = CHR$(27)
        CASE "space": QBTok$ = " "
        CASE "enter": QBTok$ = CHR$(13)
        CASE "up": QBTok$ = CHR$(0) + CHR$(72)
        CASE "down": QBTok$ = CHR$(0) + CHR$(80)
        CASE "left": QBTok$ = CHR$(0) + CHR$(75)
        CASE "right": QBTok$ = CHR$(0) + CHR$(77)
        CASE "f10": QBTok$ = CHR$(0) + "D"
        CASE "f9": QBTok$ = CHR$(0) + "C"
        CASE ELSE: QBTok$ = qbt$
    END SELECT
END FUNCTION

' One line for the screen as it is at call qbn&. The file is closed between calls, since the program
' may CLOSE all its files.
SUB QBHash (qbn&)
    OPEN "poll-hashes.txt" FOR APPEND AS #98
    PRINT #98, LTRIM$(STR$(qbn&)); " "; QBScreen$
    CLOSE #98
END SUB

' A hash of the page that is shown: its size, its bytes and its palette. Each step is a bijection of
' the hash's state, so a screen that differs in one 32-bit word only, or in one colour only, never gives
' the same hash.
FUNCTION QBScreen$
    DIM qbm AS _MEM, qbh AS _UNSIGNED _INTEGER64, qbo AS _OFFSET, qbe AS _OFFSET
    qbd& = _DISPLAY
    qbh = 2166136261
    QBMix qbh, _WIDTH(qbd&)
    QBMix qbh, _HEIGHT(qbd&)
    QBMix qbh, _PIXELSIZE(qbd&)
    qbm = _MEMIMAGE(qbd&)
    qbo = qbm.OFFSET: qbe = qbo + qbm.SIZE
    DO WHILE qbo + 4 <= qbe
        QBMix qbh, _MEMGET(qbm, qbo, _UNSIGNED LONG)
        qbo = qbo + 4
    LOOP
    DO WHILE qbo < qbe
        QBMix qbh, _MEMGET(qbm, qbo, _UNSIGNED _BYTE)
        qbo = qbo + 1
    LOOP
    _MEMFREE qbm
    IF _PIXELSIZE(qbd&) < 4 THEN
        qbc% = 15
        IF _PIXELSIZE(qbd&) = 1 THEN qbc% = 255
        FOR qbi% = 0 TO qbc%
            QBMix qbh, _PALETTECOLOR(qbi%, qbd&) AND &HFFFFFF
        NEXT
    END IF
    QBScreen$ = HEX$(qbh)
END FUNCTION

' The last step of MurmurHash3 (32 bits) for every word. A multiplication carries only upwards, so with
' one of them a difference in the highest bit stays a difference in known bits, which the next word can
' cancel; two with the high bits brought down before, between and after them spread it.
SUB QBMix (qbh AS _UNSIGNED _INTEGER64, qbv AS _UNSIGNED LONG)
    qbh = qbh XOR qbv
    qbh = ((qbh XOR (qbh \ 65536)) * 2246822507) AND &HFFFFFFFF&&
    qbh = ((qbh XOR (qbh \ 8192)) * 3266489909) AND &HFFFFFFFF&&
    qbh = qbh XOR (qbh \ 65536)
END SUB

SUB QBDump (qbtag$)
    _SAVEIMAGE qbtag$ + ".png"
END SUB

' The program's own END (its exit path) waits for a key in the window, which the run's
' exit-input script types once exitready exists (scripts/oracle-programs.sh).
SUB QBExit
    QBDump "exit"
    OPEN "exitready" FOR OUTPUT AS #99
    CLOSE #99
END SUB

FUNCTION QBKey$
    qbFr& = qbFr& + 1
    QBHash qbFr&
    qbk$ = ""
    FOR qbi% = 1 TO qbNK%
        IF qbKF&(qbi%) = qbFr& THEN qbk$ = qbKV$(qbi%)
    NEXT
    IF qbEvery& > 0 THEN
        IF qbFr& MOD qbEvery& = 0 THEN QBDump "f" + RIGHT$("00000" + LTRIM$(STR$(qbFr&)), 5)
    END IF
    IF qbMax& > 0 THEN
        IF qbFr& >= qbMax& THEN
            QBDump "final"
            SYSTEM
        END IF
    END IF
    QBKey$ = qbk$
END FUNCTION

SUB QBAsk
    STATIC qban%
    qban% = qban% + 1
    qbk$ = QBKey$
    QBDump "a" + RIGHT$("00" + LTRIM$(STR$(qban%)), 3)
    OPEN "ask" + LTRIM$(STR$(qban%)) FOR OUTPUT AS #99
    CLOSE #99
END SUB

FUNCTION QBWait$
    qbWI% = qbWI% + 1
    QBDump "w" + RIGHT$("00" + LTRIM$(STR$(qbWI%)), 3)
    IF qbWI% > qbWN% THEN
        QBDump "waitend"
        SYSTEM 3
    END IF
    QBWait$ = qbWK$(qbWI%)
END FUNCTION
