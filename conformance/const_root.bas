' CONST: the ROOT operator with results that are exact: signs of both operands, exponents below and above 1, precedence beside ^, unary minus, * and +, right association, integer, unsigned and float operands, CONST operands and suffixed CONSTs (inexact results are in const_root_x87)
$CONSOLE:ONLY
CONST r1 = 16 ROOT 0.5, r2 = 64 ROOT -2, r3 = 4 ROOT 2, r4 = 81 ROOT 4, r5 = 2 ROOT 1
PRINT r1; r2; r3; r4; r5
CONST n1 = (-8) ROOT 1, n2 = (-16) ROOT 0.5, n3 = (-4) ROOT -1, n4 = -16 ROOT 2, n5 = -8 ROOT 0.25
PRINT n1; n2; n3; n4; n5
CONST p1 = 2 ^ 4 ROOT 2, p2 = 2 * 16 ROOT 2, p3 = 16 ROOT 2 + 1, p4 = 65536 ROOT 4 ROOT 0.5, p5 = 1 + 9 ROOT 2 * 2
PRINT p1; p2; p3; p4; p5
CONST t1 = 16% ROOT 2, t2 = 16& ROOT 2&, t3 = 16&& ROOT 2, t4 = 16~% ROOT 2~&, t5 = 16## ROOT 2##, t6 = 16# ROOT 2!, t7 = 16.0 ROOT 0.5
PRINT t1; t2; t3; t4; t5; t6; t7
CONST u1 = 18446744073709551615~&& ROOT 2, u2 = 0 ROOT 2, u3 = 1 ROOT 7
PRINT u1; u2; u3
CONST bv = 81, b1 = bv ROOT 4, b2 = bv ROOT 2 ROOT 1
PRINT b1; b2
CONST s1# = 16 ROOT 2, s2! = 9 ROOT 0.5, s3& = 16 ROOT 2, s4~& = 64 ROOT 2, s5## = 64 ROOT -2, s6% = 4 ROOT 0.5
PRINT s1#; s2!; s3&; s4~&; s5##; s6%
PRINT r2 / 3; r3 * 3; r1 \ 3; r2 + 1; -r3
CONST z1 = 4 ROOT 0, z2 = -4 ROOT 0, z3# = 4 ROOT 0, z4 = 1 ROOT 0, z5 = 0.5 ROOT 0
PRINT z1; z2; z3#; z4; z5; z1 + 1
show
SYSTEM

SUB show
    CONST inner = 256 ROOT 4
    PRINT inner
END SUB
