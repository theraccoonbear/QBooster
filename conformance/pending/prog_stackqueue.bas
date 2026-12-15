' Program: stack and circular queue built on arrays; balanced-bracket checker and postfix evaluator
' Pending: waits on #3 (SUB/FUNCTION, CONST) and #6 (arrays)
$CONSOLE:ONLY
CONST CAP = 8
DIM SHARED stk(1 TO 32) AS DOUBLE
DIM SHARED sp AS INTEGER
DIM SHARED q(0 TO CAP - 1) AS INTEGER
DIM SHARED qHead AS INTEGER, qTail AS INTEGER, qCount AS INTEGER
DIM i AS INTEGER, v AS INTEGER

PRINT "Stack:"
FOR i = 1 TO 5
    Push i * i
NEXT i
PRINT "depth ="; sp
DO WHILE sp > 0
    PRINT Pop#;
LOOP
PRINT
PRINT "pop on empty ->"; Pop#

PRINT "Queue:"
FOR i = 1 TO 10
    IF Enqueue%(i * 10) THEN
        PRINT "in"; i * 10;
    ELSE
        PRINT "full at"; i * 10;
    END IF
NEXT i
PRINT
FOR i = 1 TO 3
    IF Dequeue%(v) THEN PRINT "out"; v;
NEXT i
PRINT
FOR i = 1 TO 4
    IF Enqueue%(i) THEN PRINT "in"; i;
NEXT i
PRINT
PRINT "count ="; qCount; "head ="; qHead; "tail ="; qTail
DO WHILE Dequeue%(v)
    PRINT v;
LOOP
PRINT
PRINT "empty dequeue ->"; Dequeue%(v)

PRINT "Brackets:"
PRINT Balanced%("(a[b]{c})"); Balanced%("(]"); Balanced%("(("); Balanced%(""); Balanced%("{[()()]}")

PRINT "Postfix:"
PRINT Postfix#("3 4 +")
PRINT Postfix#("5 1 2 + 4 * + 3 -")
PRINT Postfix#("2 3 4 * +")
PRINT Postfix#("10 4 /")
PRINT Postfix#("7 2 -")
SYSTEM

SUB Push (x AS DOUBLE)
    IF sp < 32 THEN sp = sp + 1: stk(sp) = x
END SUB

FUNCTION Pop#
    IF sp > 0 THEN
        Pop# = stk(sp)
        sp = sp - 1
    ELSE
        Pop# = -999
    END IF
END FUNCTION

FUNCTION Enqueue% (x AS INTEGER)
    IF qCount = CAP THEN Enqueue% = 0: EXIT FUNCTION
    q(qTail) = x
    qTail = (qTail + 1) MOD CAP
    qCount = qCount + 1
    Enqueue% = -1
END FUNCTION

FUNCTION Dequeue% (x AS INTEGER)
    IF qCount = 0 THEN Dequeue% = 0: EXIT FUNCTION
    x = q(qHead)
    qHead = (qHead + 1) MOD CAP
    qCount = qCount - 1
    Dequeue% = -1
END FUNCTION

FUNCTION Balanced% (s AS STRING)
    DIM i AS INTEGER, c AS STRING, k AS INTEGER, o AS INTEGER
    sp = 0
    Balanced% = -1
    FOR i = 1 TO LEN(s)
        c = MID$(s, i, 1)
        k = INSTR("([{", c)
        IF k > 0 THEN
            Push k
        ELSE
            o = INSTR(")]}", c)
            IF o > 0 THEN
                IF Pop# <> o THEN Balanced% = 0: sp = 0: EXIT FUNCTION
            END IF
        END IF
    NEXT i
    IF sp <> 0 THEN Balanced% = 0
    sp = 0
END FUNCTION

FUNCTION Postfix# (expr AS STRING)
    DIM i AS INTEGER, tok AS STRING, c AS STRING, a AS DOUBLE, b AS DOUBLE
    sp = 0
    FOR i = 1 TO LEN(expr) + 1
        IF i <= LEN(expr) THEN c = MID$(expr, i, 1) ELSE c = " "
        IF c = " " THEN
            IF tok <> "" THEN
                IF INSTR("+-*/", tok) > 0 THEN
                    b = Pop#: a = Pop#
                    SELECT CASE tok
                        CASE "+": Push a + b
                        CASE "-": Push a - b
                        CASE "*": Push a * b
                        CASE "/": Push a / b
                    END SELECT
                ELSE
                    Push VAL(tok)
                END IF
                tok = ""
            END IF
        ELSE
            tok = tok + c
        END IF
    NEXT i
    Postfix# = Pop#
END FUNCTION
