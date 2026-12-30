SCREEN 13
MYVAR% = 1
X1% = 0
X2% = 313
YANKEE$ = "L10 > CC D E C E L5 D L10 CC DE L5 C < B > L10 CC D E F E D C < B G A B L5 >C C"
BS$ = "BD6 BL8 S10 U12 R5 M+2,+ 2 D2 M-2,+ 2 NL4 M+2,+ 2 D2 M-2,+ 2 NL5 BR7 R5 M+2,-2 U2 M-2,- 2 L3 M-2,-2 U2 M+2,-2 R5"
S$ = "S10 R5 M+2,-2 U2 M-2,- 2 L3 M-2,-2 U2 M+2,-2 R5"
B$ = "S10 U12 R5 M+2,+ 2 D2 M-2,+ 2 NL4 M+2,+ 2 D2 M-2,+ 2 NL5"
FOR I% = 1 TO 35
LINE (X1%, 100)-(X1%, 100), 0
DRAW "C15 X" + VARPTR$(S$)
LINE (X2%, 100)-(X2%, 100), 0
DRAW "C15 X" + VARPTR$(B$)
SOUND 32000, 1
LINE (X1%, 100)-(X1%, 100), 0
DRAW "C0 X" + VARPTR$(S$)
LINE (X2%, 100)-(X2%, 100), 0
DRAW "C0 X" + VARPTR$(B$)
X1% = X1% + 5
X2% = X2% - 5
NEXT I%
LINE (160, 100)-(160, 100), 0
DRAW "C15 X" + VARPTR$(BS$)
RANDOMIZE TIMER
FOR I% = 1 TO 10
XX%(I%) = INT(RND * 300) + 10
SS%(I%) = INT(RND * 20) + 15
YY%(I%) = 201
NEXT I%
FOR L2% = 1 TO 2
FOR L% = 1 TO 37
LINE (160, 100)-(160, 100), 0
IF L% = 1 THEN TRN$ = "TA0"
IF L% = 2 THEN TRN$ = "TA10"
IF L% = 3 THEN TRN$ = "TA20"
IF L% = 4 THEN TRN$ = "TA30"
IF L% = 5 THEN TRN$ = "TA40"
IF L% = 6 THEN TRN$ = "TA50"
IF L% = 7 THEN TRN$ = "TA60"
IF L% = 8 THEN TRN$ = "TA70"
IF L% = 9 THEN TRN$ = "TA80"
IF L% = 10 THEN TRN$ = "TA90"
IF L% = 11 THEN TRN$ = "TA100"
IF L% = 12 THEN TRN$ = "TA110"
IF L% = 13 THEN TRN$ = "TA120"
IF L% = 14 THEN TRN$ = "TA130"
IF L% = 15 THEN TRN$ = "TA140"
IF L% = 16 THEN TRN$ = "TA150"
IF L% = 17 THEN TRN$ = "TA160"
IF L% = 18 THEN TRN$ = "TA170"
IF L% = 19 THEN TRN$ = "TA180"
IF L% = 20 THEN TRN$ = "TA190"
IF L% = 21 THEN TRN$ = "TA200"
IF L% = 22 THEN TRN$ = "TA210"
IF L% = 23 THEN TRN$ = "TA220"
IF L% = 24 THEN TRN$ = "TA230"
IF L% = 25 THEN TRN$ = "TA240"
IF L% = 26 THEN TRN$ = "TA250"
IF L% = 27 THEN TRN$ = "TA260"
IF L% = 28 THEN TRN$ = "TA270"
IF L% = 29 THEN TRN$ = "TA280"
IF L% = 30 THEN TRN$ = "TA290"
IF L% = 31 THEN TRN$ = "TA300"
IF L% = 32 THEN TRN$ = "TA310"
IF L% = 33 THEN TRN$ = "TA320"
IF L% = 34 THEN TRN$ = "TA330"
IF L% = 35 THEN TRN$ = "TA340"
IF L% = 36 THEN TRN$ = "TA350"
IF L% = 37 THEN TRN$ = "TA360"
FOR I% = 1 TO 10
LINE (XX%(I%), YY%(I%))-(XX%(I%), YY%(I%) + 5), 25
NEXT I%
LINE (160, 100)-(160, 100), 0
DRAW "C0 X" + VARPTR$(TRN$)
DRAW "C15 X" + VARPTR$(BS$)
SOUND 32000, .75
LINE (160, 100)-(160, 100), 0
DRAW "C0 X" + VARPTR$(BS$)
FOR I% = 1 TO 10
LINE (XX%(I%), YY%(I%))-(XX%(I%), YY%(I%) + 5), 0
NEXT I%
FOR I% = 1 TO 10
YY%(I%) = YY%(I%) - SS%(I%)
IF YY%(I%) + 5 < 0 THEN YY%(I%) = 201
NEXT I%
NEXT L%
NEXT L2%
LINE (160, 100)-(160, 100), 0
DRAW "C15 X" + VARPTR$(BS$)
FOR C% = 16 TO 30
COLOR C%
LOCATE 17, 17
PRINT "PUBLISHING"
SOUND 32000, 3
NEXT C%
FOR C% = 16 TO 30
COLOR C%
LOCATE 18, 18
PRINT "PRESENTS"
SOUND 32000, 3
NEXT C%
X$ = INPUT$(1)
CLS
PAINT (10, 10), 16
TITLE$ = "U5 R3 D2 L3 M+ 3,+ 3 BR 3 U5 NR3 D2 NR2 D3 R3 BR3 BU 5 M+ 2,+ 5 M+ 2, - 5 BD5 BR3 U5 R3 D5 NL3 BR3 NU5 R3 BR3 NU5 R3 NU5 BR5 U5 NL2 R2 BD5 BR3 NU5 BR3 U5 R3 D5 NL3 BR3 U5 M+ 3,+ 5 U5"
XX% = 140
LINE (XX%, 100)-(XX%, 100), 197
DRAW "S1"
DRAW "C15 X" + VARPTR$(TITLE$)
X$ = INPUT$(1)
PLAY "MB"
PLAY "O" + STR$(2)
PLAY "X" + VARPTR$(YANKEE$)
FOR S% = 1 TO 50
IF S% = 1 THEN SZ$ = "S1"
IF S% = 2 THEN SZ$ = "S2"
IF S% = 3 THEN SZ$ = "S3"
IF S% = 4 THEN SZ$ = "S4"
IF S% = 5 THEN SZ$ = "S5"
IF S% = 6 THEN SZ$ = "S6"
IF S% = 7 THEN SZ$ = "S7"
IF S% = 8 THEN SZ$ = "S8"
IF S% = 9 THEN SZ$ = "S9"
IF S% = 10 THEN SZ$ = "S10"
IF S% = 11 THEN SZ$ = "S11"
IF S% = 12 THEN SZ$ = "S12"
IF S% = 13 THEN SZ$ = "S13"
IF S% = 14 THEN SZ$ = "S14"
IF S% = 15 THEN SZ$ = "S15"
IF S% = 16 THEN SZ$ = "S16"
IF S% = 17 THEN SZ$ = "S17"
IF S% = 18 THEN SZ$ = "S18"
IF S% = 19 THEN SZ$ = "S19"
IF S% = 20 THEN SZ$ = "S20"
IF S% = 21 THEN SZ$ = "S21"
IF S% = 22 THEN SZ$ = "S22"
IF S% = 23 THEN SZ$ = "S23"
IF S% = 24 THEN SZ$ = "S24"
IF S% = 25 THEN SZ$ = "S25"
IF S% = 26 THEN SZ$ = "S26"
IF S% = 27 THEN SZ$ = "S27"
IF S% = 28 THEN SZ$ = "S28"
IF S% = 29 THEN SZ$ = "S29"
IF S% = 30 THEN SZ$ = "S30"
IF S% = 31 THEN SZ$ = "S31"
IF S% = 32 THEN SZ$ = "S32"
IF S% = 33 THEN SZ$ = "S33"
IF S% = 34 THEN SZ$ = "S34"
IF S% = 35 THEN SZ$ = "S35"
IF S% = 36 THEN SZ$ = "S36"
IF S% = 37 THEN SZ$ = "S37"
IF S% = 38 THEN SZ$ = "S38"
IF S% = 39 THEN SZ$ = "S39"
IF S% = 40 THEN SZ$ = "S40"
IF S% = 41 THEN SZ$ = "S41"
IF S% = 42 THEN SZ$ = "S42"
IF S% = 43 THEN SZ$ = "S43"
IF S% = 44 THEN SZ$ = "S44"
IF S% = 45 THEN SZ$ = "S45"
IF S% = 46 THEN SZ$ = "S46"
IF S% = 47 THEN SZ$ = "S47"
IF S% = 48 THEN SZ$ = "S48"
IF S% = 49 THEN SZ$ = "S49"
IF S% = 50 THEN SZ$ = "S50"
LINE (XX%, 100)-(XX%, 100), 179
IF S% >= 1 AND S% <= 5 THEN GOTO N1
IF S% >= 6 AND S% <= 15 THEN GOTO N2
IF S% >= 16 AND S% <= 20 THEN GOTO N3
IF S% >= 21 AND S% <= 25 THEN GOTO N4
IF S% >= 26 AND S% <= 30 THEN GOTO N5
IF S% >= 31 AND S% <= 35 THEN GOTO N6
IF S% >= 36 AND S% <= 40 THEN GOTO N7
IF S% >= 41 AND S% <= 45 THEN GOTO N8
IF S% >= 46 AND S% <= 50 THEN GOTO N9
N1:
DRAW "C19 X" + VARPTR$(SZ$)
DRAW "C19 X" + VARPTR$(TITLE$)
GOTO TTT
N2:
DRAW "C21 X" + VARPTR$(SZ$)
DRAW "C21 X" + VARPTR$(TITLE$)
GOTO TTT
N3:
DRAW "C4 X" + VARPTR$(SZ$)
DRAW "C4 X" + VARPTR$(TITLE$)
GOTO TTT
N4:
DRAW "C4 X" + VARPTR$(SZ$)
DRAW "C4 X" + VARPTR$(TITLE$)
GOTO TTT
N5:
DRAW "C4 X" + VARPTR$(SZ$)
DRAW "C4 X" + VARPTR$(TITLE$)
GOTO TTT
N6:
DRAW "C4 X" + VARPTR$(SZ$)
DRAW "C4 X" + VARPTR$(TITLE$)
GOTO TTT
N7:
DRAW "C4 X" + VARPTR$(SZ$)
DRAW "C4 X" + VARPTR$(TITLE$)
GOTO TTT
N8:
DRAW "C4 X" + VARPTR$(SZ$)
DRAW "C4 X" + VARPTR$(TITLE$)
GOTO TTT
N9:
DRAW "C4 X" + VARPTR$(SZ$)
DRAW "C4 X" + VARPTR$(TITLE$)
TTT:
SOUND 32000, 1
LINE (XX%, 100)-(XX%, 100), 179
DRAW "C16 X" + VARPTR$(TITLE$)
XX% = XX% - 7
NEXT S%
LINE (XX%, 100)-(XX%, 100), 179
DRAW "C4 X" + VARPTR$(TITLE$)
X$ = INPUT$(1)
CLS
PRINT "What difficulty level would you like? A,B,C,D, OR E."
QUESTION:
LVL$ = INPUT$(1)
IF LVL$ = "a" OR LVL$ = "A" THEN GOTO GOODLEVEL
IF LVL$ = "b" OR LVL$ = "B" THEN GOTO GOODLEVEL
IF LVL$ = "c" OR LVL$ = "C" THEN GOTO GOODLEVEL
IF LVL$ = "d" OR LVL$ = "D" THEN GOTO GOODLEVEL
IF LVL$ = "e" OR LVL$ = "E" THEN GOTO GOODLEVEL
GOTO QUESTION
GOODLEVEL:
IF LVL$ = "a" OR LVL$ = "A" THEN LVL% = 10
IF LVL$ = "b" OR LVL$ = "B" THEN LVL% = 12
IF LVL$ = "c" OR LVL$ = "C" THEN LVL% = 14
IF LVL$ = "d" OR LVL$ = "D" THEN LVL% = 16
IF LVL$ = "e" OR LVL$ = "E" THEN LVL% = 20
RDCT% = LVL%
CLS
SCREEN 9
PRINT "You will be asked questions relating to the revolutionary war."
PRINT "For every correct answer you get your troops will eliminate one"
PRINT "Redcoat.  For every incorrect answer the red coats will march"
PRINT "closer to the city.  If the Redcoats reach the city you lose and"
PRINT "they will invade the city."
PRINT
COLOR 4
PRINT "PLEASE CHECK AND MAKE SURE THAT YOUR CAPS-LOCK KEY IS ON FOR THIS PROGRAM"
COLOR 15
X$ = INPUT$(1)
SCREEN 13
CLS
X% = 10
PAINT (10, 10), 32
LINE (0, 0)-(320, 100), 0, BF
LINE (0, 180)-(320, 200), 2, BF
REDCOAT1$ = "C0 L3 U1 C15 U5 R1 ND5 R3 D3 L1 U2 L2 R2 D3 C0 R3 BU5 BL4 C4 U4 L1 D4 L1 U4 R1 U1 C12 U3 R1 D2 L2 D1 U4 C0 L1 R4 BD3 BL6 C0 M+ 6,+ 6"
REDCOAT2$ = "C32 L3 U1 U5 R1 ND5 R3 D3 L1 U2 L2 R2 D3  R3 BU5 BL4  U4 L1 D4 L1 U4 R1 U1  U3 R1 D2 L2 D1 U4  L1 R4 BD3 BL6  M+ 6,+ 6"
REDCOAT3$ = "C0 L3 U1 C15 U5 R1 ND5 U1 C4 U4 L1 D4 L1 U4 R1 U1 C12 U3 R1 D2 L2 D1 U4 C0 L1 R4 BD3 BL6 C0 M+ 6,+ 6"
REDCOAT4$ = "C32 L3 U1 U5 R1 ND5 R3 D3 L1 U2 L2 R2 D3 R3 BU5 BL4  U4 L1 D4 L1 U4 R1 U1  U3 R1 D2 L2 D1 U4  L1 R4 BD3 BL6  M+ 6,+ 6"
CITY$ = "C20 U20 R10 U10 R20 D6 R6 U10 R10 D20 R10 D14 L55 BU5 BR10 P20, 20"
DEADCOAT$ = "A1 C0 L3 U1 C15 U5 R1 ND5 U1 C4 U4 L1 D4 L1 U4 R1 U1 C12 U3 R1 D2 L2 D1 U4 C0 L1 R4 BD3 BL6 C0 M+ 6,+ 6"
LINE (250, 179)-(250, 179), 20
DRAW "C20 X" + VARPTR$(CITY$)
RANDOMIZE TIMER
QAGAIN:
LINE (0, 0)-(320, 75), 0, BF
V% = INT(RND * 30) + 1
VV% = INT(RND * 2) + 1
IF V% = 1 THEN GOSUB Q1
IF V% = 2 THEN GOSUB Q2
IF V% = 3 THEN GOSUB Q3
IF V% = 4 THEN GOSUB Q4
IF V% = 5 THEN GOSUB Q5
IF V% = 6 THEN GOSUB Q6
IF V% = 7 THEN GOSUB Q7
IF V% = 8 THEN GOSUB Q8
IF V% = 9 THEN GOSUB Q9
IF V% = 10 THEN GOSUB Q10
IF V% = 11 THEN GOSUB Q11
IF V% = 12 THEN GOSUB Q12
IF V% = 13 THEN GOSUB Q13
IF V% = 14 THEN GOSUB Q14
IF V% = 15 THEN GOSUB Q15
IF V% = 16 THEN GOSUB Q16
IF V% = 17 THEN GOSUB Q17
IF V% = 18 THEN GOSUB Q18
IF V% = 19 THEN GOSUB Q19
IF V% = 20 THEN GOSUB Q20
IF V% = 21 THEN GOSUB Q21
IF V% = 22 THEN GOSUB Q22
IF V% = 23 THEN GOSUB Q23
IF V% = 24 THEN GOSUB Q24
IF V% = 25 THEN GOSUB Q25
IF V% = 26 THEN GOSUB Q26
IF V% = 27 THEN GOSUB Q27
IF V% = 28 THEN GOSUB Q28
IF V% = 29 THEN GOSUB Q29
IF V% = 30 THEN GOSUB Q30
LOCATE 1, 1
PRINT Q$
LOCATE 6, 2
A1$ = "A: "
INPUT ANS$
A1$ = A1$ + ANS$
IF A1$ = "A: E" THEN END
IF A1$ = A$ THEN GOTO SHOOTEM
A1$ = ""
A$ = ""
ANS$ = ""
IF X% > 245 THEN GOTO INVASION
LINE (X%, 179)-(X%, 179), 32
DRAW "C0 X" + VARPTR$(REDCOAT1$)
PLAY "MF"
SOUND 37, 2
SOUND 32000, 1.5
LINE (X%, 179)-(X%, 179), 32
X% = X% + 3
DRAW "C32 X" + VARPTR$(REDCOAT2$)
SOUND 32000, 6
LINE (X%, 179)-(X%, 179), 31
DRAW "C32 X" + VARPTR$(REDCOAT3$)
SOUND 37, 2
SOUND 32000, 1.5
LINE (0, 160)-(X% - 4, 173), 32, BF
LINE (X%, 179)-(X%, 179), 32
DRAW "C32 X" + VARPTR$(REDCOAT4$)
X% = X% + 3
LINE (X%, 179)-(X%, 179), 31
DRAW "C32 X" + VARPTR$(REDCOAT3$)
PLAY "MB"
GOTO QAGAIN
Q1:
Q$ = "Q: What year was the battle of Yorktown? 1782 or 1783."
A$ = "A: 1782"
RETURN
Q2:
Q$ = "Q: What was the style of architecture after the war? Georgian or Colonial."
A$ = "A: GEORGIAN"
RETURN
Q3:
Q$ = "Q: Georgian architecture was? Unbalanced or symetrical."
A$ = "A: SYMETRICAL"
RETURN
Q4:
Q$ = "Q: ___ Crates of tea were thrown in the boston tea party? 420 or 340."
A$ = "A: 340"
RETURN
Q5:
Q$ = "Q: Deborah Sampson was? A soldier or a nurse."
A$ = "A: A SOLDIER"
RETURN
Q6:
Q$ = "Q: Why parliment wanted to tax the colonies. War debts or construction."
A$ = "A: WAR DEBTS"
RETURN
Q7:
Q$ = "Q: The stamp act taxed? Tea or newspapers."
A$ = "A: NEWSPAPERS"
RETURN
Q8:
Q$ = "Q: In what year did the European revolution begin?  1789 or 1788."
A$ = "A: 1789"
RETURN
Q9:
Q$ = "Q: What year did the reign of terror begin?  1793 or 1795."
A$ = "A: 1793"
RETURN
Q10:
Q$ = "Q: On July 14, 1790 France got what?  a constitution or a president."
A$ = "A: A CONSTITUTION"
RETURN
Q11:
Q$ = "Q: What year did the reign of terror end?  1793 or 1794."
A$ = "A: 1794"
RETURN
Q12:
Q$ = "Q: What hit Lisbon, Portugal in 1775?  an earthquake or a hurricane."
A$ = "A: AN EARTHQUAKE"
RETURN
Q13:
Q$ = "Q: What Jean Rosseau wrote in 1762?  social contract or citizen rights."
A$ = "A: SOCIAL CONTRACT"
RETURN
Q14:
Q$ = "Q: Who brought forth the issue of freedom of speech, press, in 1764?  John Wilkes or Thomas Paine"
A$ = "A: JOHN WILKES"
RETURN
Q15:
Q$ = "Q: What country led the world in sciences in the 1760's?  Britian or France."
A$ = "A: BRITIAN"
RETURN
Q16:
Q$ = "In 1769 James Watt started the ________ with his steam engine?  Industrial revolution or Technological age."
A$ = "A: INDUSTRIAL REVOLUTION"
RETURN
Q17:
Q$ = "Q: Who sailed for britian and circumnavigated New Zealand?  James Cook or Jean Rosseau."
A$ = "A: JAMES COOK"
RETURN
Q18:
Q$ = "Q: In what year did the boston tea party take place?  1773 or 1774."
A$ = "A: 1773"
RETURN
Q19:
Q$ = "Q: In 1764 the sugar act taxed what?  Mollasses or candy."
A$ = "A: MOLLASSES"
RETURN
Q20:
Q$ = "Q: The stamp tax was repealed when?  1766 or 1767."
A$ = "A: 1766"
RETURN
Q21:
Q$ = "Q: The Decleration of Independence was signed when?  1776 or 1775."
A$ = "A: 1776"
RETURN
Q22:
Q$ = "Q: the Declaratory Act stated that england could _____ the colonies?  tax or attack."
A$ = "A: TAX"
RETURN
Q23:
Q$ = "Q: The Townshend Acts taxed ______?  Glass or Silver."
A$ = "A: GLASS"
RETURN
Q24:
Q$ = "Q: The king who taxed the colonies after the war?  George the III or George the IV."
A$ = "A: GEORGE THE III"
RETURN
Q25:
Q$ = "Q: In 1781 William Herschel discovered what?  Uranus or Pluto."
A$ = "A: URANUS"
RETURN
Q26:
Q$ = "Q: _______ Montgolflier invented the hot air ballon in 1783?  Joseph or John."
A$ = "A: JOSEPH"
RETURN
Q27:
Q$ = "Q: The metric system came about in ____ and wasn't accepted in the U.S.?  1790 or 1791."
A$ = "A: 1790"
RETURN
Q28:
Q$ = "Q: King Louis the _____ was executed in 1792?  XIV OR XVI."
A$ = "A: XVI"
RETURN
Q29:
Q$ = "Q: In ____ Antoine Laurent Lavoisier introduced many chemistry methods?  1775 or 1774."
A$ = "A: 1774"
RETURN
Q30:
Q$ = "Q: In 1793 Philippe Pinel helped?  The sick or the insane "
A$ = "A: THE INSANE"
RETURN
SHOOTEM:
A$ = ""
A1$ = ""
ANS$ = ""
SOUND 37, 2
RDCT% = RDCT% - 1
IF RDCT% <= 0 THEN GOTO GotEmAll
LINE (X%, 179)-(X%, 179), 11
DRAW "C0 X" + VARPTR$(DEADCOAT$)
DRAW "TA360"
GOTO QAGAIN
GotEmAll:
CLS
PAINT (10, 10), 197
FLASHIT:
R% = 43
X1% = 0
X2% = 320
FOR L% = 1 TO 9
R% = 43
FOR C% = 16 TO 30
CIRCLE (X1%, 100), R%, C%
PAINT (X1%, 100), C%
CIRCLE (X2%, 100), R%, C%
PAINT (X2%, 100), C%
X$ = INKEY$
IF X$ = "" THEN GOTO SKIP
GOTO DONE
SKIP:
R% = R% - 3
NEXT C%
X1% = X1% + 20
X2% = X2% - 20
NEXT L%
GOTO FLASHIT
DONE:
CLS
PAINT (10, 10), 197
YOUWON$ = "BD4 BL20 U5 NM-3,-3 M+3,-3 BD8 BR4 M-1,-1 U6 M+1,-1 R3 M+1,+ 1 D6 M-1,+1 NL3 BR5 M-1,-1 NU7 M+1,+1 R4 NU8 BR6 M-1,-1 NU7 M+1,+1 R2 NU8 R2 M+1,-1 NU7 BD1 BR4 M-1,-1 U6 M+1,-1 R3 M+1,+1 D6 M-1,+1 NL3 BR4 U8 M+4, +8 U8"
X% = 160
PLAY "MB"
PLAY "O" + STR$(2)
PLAY "X" + VARPTR$(YANKEE$)
FOR S% = 1 TO 50
IF S% = 1 THEN SZ$ = "S1"
IF S% = 2 THEN SZ$ = "S2"
IF S% = 3 THEN SZ$ = "S3"
IF S% = 4 THEN SZ$ = "S4"
IF S% = 5 THEN SZ$ = "S5"
IF S% = 6 THEN SZ$ = "S6"
IF S% = 7 THEN SZ$ = "S7"
IF S% = 8 THEN SZ$ = "S8"
IF S% = 9 THEN SZ$ = "S9"
IF S% = 10 THEN SZ$ = "S10"
IF S% = 11 THEN SZ$ = "S11"
IF S% = 12 THEN SZ$ = "S12"
IF S% = 13 THEN SZ$ = "S13"
IF S% = 14 THEN SZ$ = "S14"
IF S% = 15 THEN SZ$ = "S15"
IF S% = 16 THEN SZ$ = "S16"
IF S% = 17 THEN SZ$ = "S17"
IF S% = 18 THEN SZ$ = "S18"
IF S% = 19 THEN SZ$ = "S19"
IF S% = 20 THEN SZ$ = "S20"
IF S% = 21 THEN SZ$ = "S21"
IF S% = 22 THEN SZ$ = "S22"
IF S% = 23 THEN SZ$ = "S23"
IF S% = 24 THEN SZ$ = "S24"
IF S% = 25 THEN SZ$ = "S25"
IF S% = 26 THEN SZ$ = "S26"
IF S% = 27 THEN SZ$ = "S27"
IF S% = 28 THEN SZ$ = "S28"
IF S% = 29 THEN SZ$ = "S29"
IF S% = 30 THEN SZ$ = "S30"
IF S% = 31 THEN SZ$ = "S31"
IF S% = 32 THEN SZ$ = "S32"
IF S% = 33 THEN SZ$ = "S33"
IF S% = 34 THEN SZ$ = "S34"
IF S% = 35 THEN SZ$ = "S35"
IF S% = 36 THEN SZ$ = "S36"
IF S% = 37 THEN SZ$ = "S37"
IF S% = 38 THEN SZ$ = "S38"
IF S% = 39 THEN SZ$ = "S39"
IF S% = 40 THEN SZ$ = "S40"
IF S% = 41 THEN SZ$ = "S41"
IF S% = 42 THEN SZ$ = "S42"
IF S% = 43 THEN SZ$ = "S43"
IF S% = 44 THEN SZ$ = "S44"
IF S% = 45 THEN SZ$ = "S45"
IF S% = 46 THEN SZ$ = "S46"
IF S% = 47 THEN SZ$ = "S47"
IF S% = 48 THEN SZ$ = "S48"
IF S% = 49 THEN SZ$ = "S49"
IF S% = 50 THEN SZ$ = "S50"
IF S% = 1 THEN TRN$ = "TA0"
IF S% = 2 THEN TRN$ = "TA10"
IF S% = 3 THEN TRN$ = "TA20"
IF S% = 4 THEN TRN$ = "TA30"
IF S% = 5 THEN TRN$ = "TA40"
IF S% = 6 THEN TRN$ = "TA50"
IF S% = 7 THEN TRN$ = "TA60"
IF S% = 8 THEN TRN$ = "TA70"
IF S% = 9 THEN TRN$ = "TA80"
IF S% = 10 THEN TRN$ = "TA90"
IF S% = 11 THEN TRN$ = "TA100"
IF S% = 12 THEN TRN$ = "TA110"
IF S% = 13 THEN TRN$ = "TA120"
IF S% = 14 THEN TRN$ = "TA130"
IF S% = 15 THEN TRN$ = "TA140"
IF S% = 16 THEN TRN$ = "TA150"
IF S% = 17 THEN TRN$ = "TA160"
IF S% = 18 THEN TRN$ = "TA170"
IF S% = 19 THEN TRN$ = "TA180"
IF S% = 20 THEN TRN$ = "TA190"
IF S% = 21 THEN TRN$ = "TA200"
IF S% = 22 THEN TRN$ = "TA210"
IF S% = 23 THEN TRN$ = "TA220"
IF S% = 24 THEN TRN$ = "TA230"
IF S% = 25 THEN TRN$ = "TA240"
IF S% = 26 THEN TRN$ = "TA250"
IF S% = 27 THEN TRN$ = "TA260"
IF S% = 28 THEN TRN$ = "TA270"
IF S% = 29 THEN TRN$ = "TA280"
IF S% = 30 THEN TRN$ = "TA290"
IF S% = 31 THEN TRN$ = "TA300"
IF S% = 32 THEN TRN$ = "TA310"
IF S% = 33 THEN TRN$ = "TA320"
IF S% = 34 THEN TRN$ = "TA330"
IF S% = 35 THEN TRN$ = "TA340"
IF S% = 36 THEN TRN$ = "TA350"
IF S% = 37 THEN TRN$ = "TA360"
LINE (X%, 100)-(X%, 100), 14
DRAW "C14 X" + VARPTR$(TRN$)
DRAW "C14 X" + VARPTR$(SZ$)
DRAW "C14 X" + VARPTR$(YOUWON$)
SOUND 32000, .75
LINE (X%, 100)-(X%, 100), 197
DRAW "C197 X" + VARPTR$(YOUWON$)
NEXT S%
CLS
IF LVL$ = "a" OR LVL$ = "A" THEN RANK$ = "MARSHAL"
IF LVL$ = "b" OR LVL$ = "B" THEN RANK$ = "LIEUTENANT"
IF LVL$ = "c" OR LVL$ = "C" THEN RANK$ = "LT. COMMANDER"
IF LVL$ = "d" OR LVL$ = "D" THEN RANK$ = "COMMANDER"
IF LVL$ = "e" OR LVL$ = "E" THEN RANK$ = "GENERAL"
SCREEN 9
PRINT "FOR YOUR USE OF YOUR MIND AND THE EXCELLENT DIRECTION"
PRINT "OF YOUR TROOPS YOU HAVE ATTAINED THE RANK OF "; RANK$
END
INVASION:
SCALE$ = "L10 FEDC < BA L5 G"
PLAY "O" + STR$(2)
PLAY "X" + VARPTR$(SCALE$)
CLS
RANDOMIZE TIMER
DO
R% = INT(RND * 25) + 1
C% = INT(RND * 40) + 1
CR% = INT(RND * 255) + 1
LOCATE R%, C%
COLOR CR%
PRINT "INVASION"
LOOP WHILE INKEY$ = ""
CLS



