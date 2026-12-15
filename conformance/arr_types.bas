' Probes arrays of INTEGER, LONG, _INTEGER64, SINGLE, DOUBLE, _FLOAT and STRING: zero initialisation, stores with conversion, suffix-typed and default (SINGLE) arrays
$CONSOLE:ONLY
Dim ai(2) As Integer, al(2) As Long, aq(2) As _Integer64
Dim as1(2) As Single, ad(2) As Double, af(2) As _Float, ast(2) As String
Dim n%(2), m&(2), r!(2), b#(2), t$(2), k&&(2), z##(2)
Dim dflt(2)
Print ai(0); al(1); aq(2); as1(0); ad(1); af(2); Len(ast(0)); "["; ast(1); "]"
Print n%(0); m&(1); r!(2); b#(0); Len(t$(1)); k&&(2); z##(0); dflt(1)
ai(0) = 2.5: ai(1) = 3.5: ai(2) = -2.5
al(0) = 2.5: al(1) = 1234567.5: al(2) = -7.5
aq(0) = 9007199254740993#: aq(1) = 2.5: aq(2) = -9223372036854775807 - 1
Print ai(0); ai(1); ai(2); al(0); al(1); al(2); aq(0); aq(1); aq(2)
as1(0) = 1 / 3: ad(0) = 1 / 3: af(0) = 1 / 3
as1(1) = 0.1: ad(1) = 0.1: af(1) = 0.1
Print as1(0); ad(0); af(0)
Print as1(1); ad(1); af(1)
Print as1(0) * 3; ad(0) * 3; as1(1) + ad(1)
ai(0) = 32767: ai(0) = ai(0) + 1
Print ai(0)
n%(1) = 7: m&(1) = 70000: r!(1) = 1.1: b#(1) = 1.1: t$(1) = "s": k&&(1) = 2 ^ 40: z##(1) = 2.2
Print n%(1); m&(1); r!(1); b#(1); t$(1); k&&(1); z##(1)
dflt(2) = 1 / 7
Print dflt(2); dflt(2) * 7
ast(2) = "abc": ast(0) = ast(2): ast(2) = "q"
Print ast(0); ast(2)
SYSTEM
