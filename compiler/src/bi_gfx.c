/* Graphics: image handles, _DEST/_SOURCE/_CONSOLE, COLOR, CLS, LOCATE, PSET, POINT, LINE, CIRCLE, PAINT,
 * _PUTIMAGE, _PRINTSTRING and the colour functions (runtime/gfx/,
 * runtime/gfx/README.md). Behaviour is pinned by conformance/gfx_*.bas and
 * console_state.bas. Statements with coordinate pairs parse here; the others
 * are table lines. The calls and their "passed" masks are those of libqb. */
#include "ext.h"
#include "names.h"

#include <stdlib.h>
#include <string.h>

/* subs_functions.bas: _RGB, _RGBA, _RGB32 and _RGBA32 return _UNSIGNED LONG */
#define COLOUR_QT QT_ULONG

static int is_minus(Token *t) {
    return t->kind == TK_OP && !strcmp(t->text, "-");
}

/* [STEP] ( x , y ): the two expressions go to args[xi] and args[yi]; returns 1 for STEP. */
static int parse_point(Parser *p, Stmt *st, int xi, int yi) {
    int step = px_accept_kw(p, "STEP");
    px_expect(p, TK_LPAREN, "'('");
    st->args[xi] = px_expr(p);
    px_expect(p, TK_COMMA, "','");
    st->args[yi] = px_expr(p);
    px_expect(p, TK_RPAREN, "')'");
    return step;
}

static int at_point(Parser *p) {
    return px_cur(p)->kind == TK_LPAREN || px_is_kw(px_cur(p), "STEP");
}

static Stmt *new_gfx_stmt(const StmtDef *d, int line, int nargs) {
    Stmt *st = px_new_stmt(ST_EXT, line);
    st->def = d;
    st->args = xcalloc((size_t)nargs, sizeof *st->args);
    st->nargs = nargs;
    return st;
}

/* The argument kinds are fixed per statement; sema types every given argument. */
static void sema_given(Sema *s, Stmt *st, int string_arg) {
    for (int i = 0; i < st->nargs; i++) {
        if (!st->args[i])
            continue;
        sx_expr(s, st->args[i]);
        if (i == string_arg)
            sx_need_str(st->args[i], st->def->kw);
        else
            sx_need_num(st->args[i], st->def->kw);
    }
}

/* A colour argument: the 32-bit pattern of its value. */
static void put_colour(StrBuf *b, Expr *e) {
    sb_puts(b, "(uint32_t)");
    ex_as(b, e, 'Q');
}

static void put_arg(StrBuf *b, Expr *e, char kind) {
    if (!e)
        sb_putc(b, '0');
    else if (kind == 'U')
        put_colour(b, e);
    else
        ex_as(b, e, kind);
}

/* Emits RT(fn)(args converted to kinds..., extra) as a statement. */
static void emit_call_kinds(Emitter *E, Stmt *st, const char *fn, const char *kinds, const char *tail_fmt, int tail) {
    StrBuf b;
    sb_init(&b);
    sb_printf(&b, QBOOSTER_RT_PREFIX "%s(", fn);
    for (int i = 0; kinds[i]; i++) {
        if (i)
            sb_puts(&b, ", ");
        put_arg(&b, st->args[i], kinds[i]);
    }
    sb_puts(&b, ", ");
    sb_printf(&b, tail_fmt, tail);
    sb_puts(&b, ");");
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

/* PSET [STEP](x, y) [, colour] */
static Stmt *parse_pset(Parser *p, const StmtDef *d, int line) {
    Stmt *st = new_gfx_stmt(d, line, 3);
    if (parse_point(p, st, 0, 1))
        st->mode |= 1;
    if (px_accept(p, TK_COMMA)) {
        st->args[2] = px_expr(p);
        st->mode |= 2;
    }
    px_expect_end(p);
    return st;
}

static void sema_pset(Sema *s, Stmt *st) { sema_given(s, st, -1); }

static void emit_pset(Emitter *E, Stmt *st) { emit_call_kinds(E, st, "pset", "RRU", "%d", st->mode); }

static void emit_preset(Emitter *E, Stmt *st) { emit_call_kinds(E, st, "preset", "RRU", "%d", st->mode); }

/* LINE [[STEP](x1, y1)] - [STEP](x2, y2) [, [colour] [, [B | BF] [, style]]] */
static Stmt *parse_line(Parser *p, const StmtDef *d, int line) {
    Stmt *st = new_gfx_stmt(d, line, 6);
    int passed = 0, bf = 0;
    if (!is_minus(px_cur(p))) {
        passed |= 1;
        if (parse_point(p, st, 0, 1))
            passed |= 4;
    }
    if (!is_minus(px_cur(p)))
        fatal_at(line, "LINE needs -(x, y), found %s", px_tok_desc(px_cur(p)));
    px_advance(p);
    if (parse_point(p, st, 2, 3))
        passed |= 2;
    if (px_accept(p, TK_COMMA)) {
        if (px_cur(p)->kind != TK_COMMA && !px_at_end(p)) {
            st->args[4] = px_expr(p);
            passed |= 8;
        }
        if (px_accept(p, TK_COMMA)) {
            if (px_accept_kw(p, "BF"))
                bf = 2;
            else if (px_accept_kw(p, "B"))
                bf = 1;
            if (px_accept(p, TK_COMMA)) {
                st->args[5] = px_expr(p);
                passed |= 16;
            }
        }
    }
    px_expect_end(p);
    st->mode = passed | bf << 16;
    return st;
}

static void sema_line(Sema *s, Stmt *st) { sema_given(s, st, -1); }

static void emit_line(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, RT("line") "(");
    const char *kinds = "RRRRUU";
    for (int i = 0; i < 6; i++) {
        if (i == 5)
            sb_printf(&b, ", %d, ", st->mode >> 16);
        else if (i)
            sb_puts(&b, ", ");
        put_arg(&b, st->args[i], kinds[i]);
    }
    sb_printf(&b, ", %d);", st->mode & 0xFFFF);
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

/* The trailing arguments of qb64pe's special formats "[,[?][,[?]...[,?]]]":
 * n slots from args[first], each after a comma; every slot but the last may
 * be left empty, the last one may not. A given slot i sets mode bit
 * (bit << i). */
static void parse_slots(Parser *p, Stmt *st, int first, int n, int bit) {
    for (int i = 0; i < n && px_accept(p, TK_COMMA); i++) {
        if (i < n - 1 && (px_cur(p)->kind == TK_COMMA || px_at_end(p)))
            continue;
        st->args[first + i] = px_expr(p);
        st->mode |= bit << i;
    }
}

/* CIRCLE [STEP](x, y), radius [, [colour] [, [start] [, [end] [, aspect]]]]
 * args: x y radius colour start end aspect; mode: sub_circle's passed mask
 * (1 STEP, 2 colour, 4 start, 8 end, 16 aspect). */
static Stmt *parse_circle(Parser *p, const StmtDef *d, int line) {
    Stmt *st = new_gfx_stmt(d, line, 7);
    if (parse_point(p, st, 0, 1))
        st->mode |= 1;
    px_expect(p, TK_COMMA, "',' after the centre");
    st->args[2] = px_expr(p);
    parse_slots(p, st, 3, 4, 2);
    px_expect_end(p);
    return st;
}

static void sema_circle(Sema *s, Stmt *st) { sema_given(s, st, -1); }

static void emit_circle(Emitter *E, Stmt *st) { emit_call_kinds(E, st, "circle", "DDDUDDD", "%d", st->mode); }

/* PAINT [STEP](x, y) [, [paint] [, [border] [, background$]]]
 * args: x y paint border background; mode: sub_paint's passed mask (1 STEP,
 * 2 paint, 4 border, 8 background). A string paint argument is a tile
 * pattern (the qbs* overload of sub_paint), a number a colour. */
#define PAINT_TILE 256

static Stmt *parse_paint(Parser *p, const StmtDef *d, int line) {
    Stmt *st = new_gfx_stmt(d, line, 5);
    if (parse_point(p, st, 0, 1))
        st->mode |= 1;
    parse_slots(p, st, 2, 3, 2);
    px_expect_end(p);
    return st;
}

static void sema_paint(Sema *s, Stmt *st) {
    for (int i = 0; i < st->nargs; i++) {
        if (!st->args[i])
            continue;
        sx_expr(s, st->args[i]);
        if (i == 4)
            sx_need_str(st->args[i], "PAINT background");
        else if (i == 2 && st->args[i]->qt == QT_STRING)
            st->mode |= PAINT_TILE;
        else
            sx_need_num(st->args[i], "PAINT");
    }
}

static void emit_paint(Emitter *E, Stmt *st) {
    int tile = st->mode & PAINT_TILE;
    emit_call_kinds(E, st, tile ? "paint_tile" : "paint", tile ? "RRSUS" : "RRUUS", "%d", st->mode & 15);
}

/* COLOR [foreground] [, [background] [, border]] */
static Stmt *parse_color(Parser *p, const StmtDef *d, int line) {
    Stmt *st = new_gfx_stmt(d, line, 3);
    for (int i = 0; i < 3; i++) {
        if (px_cur(p)->kind != TK_COMMA && !px_at_end(p)) {
            st->args[i] = px_expr(p);
            st->mode |= 1 << i;
        }
        if (!px_accept(p, TK_COMMA))
            break;
    }
    px_expect_end(p);
    return st;
}

static void sema_color(Sema *s, Stmt *st) { sema_given(s, st, -1); }

static void emit_color(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, RT("color") "(");
    for (int i = 0; i < 3; i++) {
        put_arg(&b, st->args[i], 'U');
        sb_puts(&b, ", ");
    }
    sb_printf(&b, "0, %d);", st->mode);
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

/* Up to n arguments, each of which may be left out: mode bit i is set for a
 * given argument i. */
static Stmt *parse_optional_args(Parser *p, const StmtDef *d, int line, int n) {
    Stmt *st = new_gfx_stmt(d, line, n);
    for (int i = 0;; i++) {
        if (i == n)
            fatal_at(line, "%s takes at most %d arguments", d->kw, n);
        if (px_cur(p)->kind != TK_COMMA && !px_at_end(p)) {
            st->args[i] = px_expr(p);
            st->mode |= 1 << i;
        }
        if (!px_accept(p, TK_COMMA))
            break;
    }
    px_expect_end(p);
    return st;
}

/* CLS [method] [, [background] [, dest]] (sub_clsDest) */
static Stmt *parse_cls(Parser *p, const StmtDef *d, int line) { return parse_optional_args(p, d, line, 3); }

static void sema_cls(Sema *s, Stmt *st) { sema_given(s, st, -1); }

static void emit_cls(Emitter *E, Stmt *st) { emit_call_kinds(E, st, "cls", "LUL", "%d", st->mode); }

/* _COPYPALETTE [source] [, destination] (sub__copypalette) */
static Stmt *parse_copypalette(Parser *p, const StmtDef *d, int line) { return parse_optional_args(p, d, line, 2); }

static void sema_copypalette(Sema *s, Stmt *st) { sema_given(s, st, -1); }

static void emit_copypalette(Emitter *E, Stmt *st) { emit_call_kinds(E, st, "copypalette", "LL", "%d", st->mode); }

/* The array argument of GET and PUT with coordinates and of PALETTE USING
 * (qb64pe's argument type -3: the bytes from an element to the end of its
 * array): NAME, NAME() or NAME(subscripts). Returns the array. */
static Var *sema_array_bytes(Sema *s, Expr *e, const char *what) {
    if (e->kind == EX_CALL && e->nargs == 0)
        e->kind = EX_VAR;
    if (e->kind == EX_VAR)
        return sx_array(s, e, what);
    sx_expr(s, e);
    if (e->kind != EX_INDEX)
        fatal_at(e->line, "%s needs an array or an array element", what);
    return e->var;
}

/* Opens a block that sets qbo to the byte offset of the element in its
 * array (0 for a whole array); then base_len() gives the call's base and
 * length arguments. */
static void open_array_bytes(StrBuf *b, Expr *e, Var *v) {
    sb_puts(b, "{ int64_t qbo = ");
    if (e->kind == EX_INDEX) {
        sb_puts(b, "(int64_t)(");
        ex_arr_offset(b, e);
        sb_printf(b, ") * (int64_t)sizeof(%s)", qt_ctype(v->type));
    } else {
        sb_putc(b, '0');
    }
    sb_puts(b, "; ");
}

static void base_len(StrBuf *b, Var *v) {
    sb_puts(b, "(void *)((char *)");
    ex_array(b, v);
    sb_puts(b, "->data + qbo), " RT("arr_bytes") "(");
    ex_array(b, v);
    sb_puts(b, ") - qbo");
}

/* PALETTE [attribute, colour] (qbg_palette); PALETTE USING array
 * (sub_paletteusing): args[0] is the array, mode PALETTE_USING */
#define PALETTE_USING 256

static Stmt *parse_palette(Parser *p, const StmtDef *d, int line) {
    Stmt *st = new_gfx_stmt(d, line, 2);
    if (px_accept_kw(p, "USING")) {
        if (px_at_end(p))
            fatal_at(line, "Expected PALETTE USING array-name");
        st->args[0] = px_expr(p);
        st->mode = PALETTE_USING;
        px_expect_end(p);
        return st;
    }
    if (!px_at_end(p)) {
        st->args[0] = px_expr(p);
        px_expect(p, TK_COMMA, "',' after the attribute");
        st->args[1] = px_expr(p);
        st->mode = 3;
    }
    px_expect_end(p);
    return st;
}

static void sema_palette(Sema *s, Stmt *st) {
    if (st->mode == PALETTE_USING) {
        Var *v = sema_array_bytes(s, st->args[0], "PALETTE USING");
        if (v->type != QT_INTEGER && v->type != QT_LONG)
            fatal_at(st->line, "Array must be of type INTEGER or LONG");
        return;
    }
    sema_given(s, st, -1);
}

static void emit_palette(Emitter *E, Stmt *st) {
    if (st->mode == PALETTE_USING) {
        Expr *e = st->args[0];
        Var *v = e->var;
        StrBuf b;
        ex_hold(E, (const ExHold[]){{e, 1, 2}}, 1, 0);
        sb_init(&b);
        open_array_bytes(&b, e, v);
        sb_puts(&b, RT("palette_using") "(");
        base_len(&b, v);
        sb_printf(&b, ", %d); }", v->type == QT_INTEGER ? 16 : 32);
        char *t = sb_take(&b);
        ex_line(E, "%s", t);
        free(t);
        return;
    }
    emit_call_kinds(E, st, "palette", "UU", "%d", st->mode);
}

/* GET [STEP](x1, y1)-[STEP](x2, y2), array [, colour] (sub_graphics_get):
 * args x1 y1 x2 y2 array colour; PUT [STEP](x, y), array [, [_CLIP]
 * [PSET | PRESET | AND | OR | XOR] [, colour]] (sub_graphics_put): args x y
 * array colour, the verb's number (1 to 5, 0 for none) in mode bits 8-10.
 * mode bits 0-2: libqb's passed mask; GETPUT_GFX tells the file forms'
 * hooks in bi_file.c to hand the statement here. */
Stmt *gfx_getput_parse(Parser *p, const StmtDef *d, int line) {
    int is_get = !strcmp(d->kw, "GET");
    Stmt *st = new_gfx_stmt(d, line, is_get ? 6 : 4);
    st->mode = GETPUT_GFX;
    if (parse_point(p, st, 0, 1))
        st->mode |= 1;
    if (is_get) {
        if (!is_minus(px_cur(p)))
            fatal_at(line, "GET needs -(x, y), found %s", px_tok_desc(px_cur(p)));
        px_advance(p);
        if (parse_point(p, st, 2, 3))
            st->mode |= 2;
        px_expect(p, TK_COMMA, "','");
        st->args[4] = px_expr(p);
        if (px_accept(p, TK_COMMA)) {
            st->args[5] = px_expr(p);
            st->mode |= 4;
        }
        px_expect_end(p);
        return st;
    }
    px_expect(p, TK_COMMA, "','");
    st->args[2] = px_expr(p);
    if (px_accept(p, TK_COMMA)) {
        static const char *const verbs[] = {"PSET", "PRESET", "AND", "OR", "XOR"};
        if (px_accept_kw(p, "_CLIP"))
            st->mode |= 2;
        for (int i = 0; i < 5; i++)
            if (px_accept_kw(p, verbs[i])) {
                st->mode |= (i + 1) << 8;
                break;
            }
        if (px_accept(p, TK_COMMA)) {
            st->args[3] = px_expr(p);
            st->mode |= 4;
        }
    }
    px_expect_end(p);
    return st;
}

void gfx_getput_sema(Sema *s, Stmt *st) {
    int is_get = !strcmp(st->def->kw, "GET");
    int ai = is_get ? 4 : 2;
    const char *what = is_get ? "GET" : "PUT";
    for (int i = 0; i < st->nargs; i++) {
        if (i == ai || !st->args[i])
            continue;
        sx_expr(s, st->args[i]);
        sx_need_num(st->args[i], what);
    }
    Var *v = sema_array_bytes(s, st->args[ai], what);
    if (qt_is_bit(v->type))
        fatal_at(st->line, "Variable/element cannot be _BIT aligned");
    if (v->type == QT_STRING || v->type == QT_UDT || v->type == QT_FLOAT)
        fatal_at(st->line, "%s with coordinates into an array of %s is not supported", what,
                 v->type == QT_UDT ? "a TYPE" : qt_name(v->type));
}

void gfx_getput_emit(Emitter *E, Stmt *st) {
    int is_get = !strcmp(st->def->kw, "GET");
    int ai = is_get ? 4 : 2;
    Expr *e = st->args[ai];
    Var *v = e->var;
    StrBuf b;
    /* the arguments of one C++ call, right to left; the array's offset is in it twice */
    ExHold refs[6];
    for (int i = 0; i <= ai + 1; i++)
        refs[ai + 1 - i] = (ExHold){st->args[i], i == ai, i == ai ? 2 : 1};
    ex_hold(E, refs, ai + 2, 0);
    sb_init(&b);
    open_array_bytes(&b, e, v);
    sb_puts(&b, is_get ? RT("graphics_get") "(" : RT("graphics_put") "(");
    for (int i = 0; i < ai; i++) {
        put_arg(&b, st->args[i], 'R');
        sb_puts(&b, ", ");
    }
    base_len(&b, v);
    sb_printf(&b, ", %d, ", qt_bits(v->type) / 8);
    if (!is_get)
        sb_printf(&b, "%d, ", st->mode >> 8 & 7);
    put_arg(&b, st->args[ai + 1], 'U');
    sb_printf(&b, ", %d); }", st->mode & 7);
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

/* SCREEN [mode] [, [colorswitch] [, [apage] [, [vpage] [, erase]]]] (qbg_screen; the mask bit of an
 * argument is 1 << its position) */
static Stmt *parse_screen(Parser *p, const StmtDef *d, int line) { return parse_optional_args(p, d, line, 5); }

static void sema_screen(Sema *s, Stmt *st) { sema_given(s, st, -1); }

static void emit_screen(Emitter *E, Stmt *st) { emit_call_kinds(E, st, "screen", "LLLLL", "%d", st->mode); }

/* LOCATE [row] [, [column] [, [cursor] [, [start] [, stop]]]] (qbg_sub_locate) */
static Stmt *parse_locate(Parser *p, const StmtDef *d, int line) { return parse_optional_args(p, d, line, 5); }

static void sema_locate(Sema *s, Stmt *st) { sema_given(s, st, -1); }

static void emit_locate(Emitter *E, Stmt *st) { emit_call_kinds(E, st, "locate", "LLLLL", "%d", st->mode); }

/* _PRINTSTRING [STEP](x, y), text$ [, image] */
static Stmt *parse_printstring(Parser *p, const StmtDef *d, int line) {
    Stmt *st = new_gfx_stmt(d, line, 4);
    if (parse_point(p, st, 0, 1))
        st->mode |= 1;
    px_expect(p, TK_COMMA, "',' after the position");
    st->args[2] = px_expr(p);
    if (px_accept(p, TK_COMMA)) {
        st->args[3] = px_expr(p);
        st->mode |= 2;
    }
    px_expect_end(p);
    return st;
}

static void sema_printstring(Sema *s, Stmt *st) { sema_given(s, st, 2); }

static void emit_printstring(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, RT("printstring") "(");
    ex_as(&b, st->args[0], 'R');
    sb_puts(&b, ", ");
    ex_as(&b, st->args[1], 'R');
    sb_puts(&b, ", ");
    ex_expr(&b, st->args[2]);
    sb_puts(&b, ", ");
    put_arg(&b, st->args[3], 'L');
    sb_printf(&b, ", %d);", st->mode);
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

/* _PUTIMAGE [[STEP](dx1, dy1)[-[STEP](dx2, dy2)]] [, [source] [, [destination]
 * [, [[STEP](sx1, sy1)[-[STEP](sx2, sy2)]] [, _SMOOTH]]]]
 * args: dx1 dy1 dx2 dy2 source destination sx1 sy1 sx2 sy2. Bits of the mask as in qbrt_gfx.h. */
static void parse_rect(Parser *p, Stmt *st, int xi, int bits[4]) {
    if (parse_point(p, st, xi, xi + 1))
        st->mode |= bits[1];
    st->mode |= bits[0];
    if (is_minus(px_cur(p))) {
        px_advance(p);
        if (parse_point(p, st, xi + 2, xi + 3))
            st->mode |= bits[3];
        st->mode |= bits[2];
    }
}

static Stmt *parse_putimage(Parser *p, const StmtDef *d, int line) {
    Stmt *st = new_gfx_stmt(d, line, 10);
    int dst_bits[4] = {1, 2, 4, 16}, src_bits[4] = {64, 256, 512, 1024};
    if (at_point(p))
        parse_rect(p, st, 0, dst_bits);
    if (px_accept(p, TK_COMMA)) {
        if (px_cur(p)->kind != TK_COMMA && !px_at_end(p)) {
            st->args[4] = px_expr(p);
            st->mode |= 8;
        }
        if (px_accept(p, TK_COMMA)) {
            if (px_cur(p)->kind != TK_COMMA && !px_at_end(p)) {
                st->args[5] = px_expr(p);
                st->mode |= 32;
            }
            if (px_accept(p, TK_COMMA)) {
                if (at_point(p))
                    parse_rect(p, st, 6, src_bits);
                if (px_accept(p, TK_COMMA)) {
                    if (!px_accept_kw(p, "_SMOOTH"))
                        fatal_at(line, "_PUTIMAGE expects _SMOOTH, found %s", px_tok_desc(px_cur(p)));
                    st->mode |= 128;
                }
            }
        }
    }
    px_expect_end(p);
    return st;
}

static void sema_putimage(Sema *s, Stmt *st) { sema_given(s, st, -1); }

static void emit_putimage(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, RT("putimage") "(");
    static const char kinds[] = "DDDDLLDDDD";
    for (int i = 0; i < 10; i++) {
        if (i)
            sb_puts(&b, ", ");
        put_arg(&b, st->args[i], kinds[i]);
    }
    sb_printf(&b, ", %d);", st->mode);
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

/* _CONSOLE ON | OFF */
static Stmt *parse_console(Parser *p, const StmtDef *d, int line) {
    Stmt *st = px_new_stmt(ST_EXT, line);
    st->def = d;
    if (px_accept_kw(p, "ON"))
        st->mode = 1;
    else if (!px_accept_kw(p, "OFF"))
        fatal_at(line, "_CONSOLE needs ON or OFF, found %s", px_tok_desc(px_cur(p)));
    px_expect_end(p);
    return st;
}

static void sema_console(Sema *s, Stmt *st) { (void)s, (void)st; }

static void emit_console(Emitter *E, Stmt *st) { ex_line(E, RT("console_show") "(%d);", st->mode); }

/* _FULLSCREEN [{_OFF|_STRETCH|_SQUAREPIXELS|OFF}][, _SMOOTH]: the method is
 * the alternative's position (0 when none), as qb64pe passes it to
 * sub__fullscreen; mode bit 3 is _SMOOTH. */
static Stmt *parse_fullscreen(Parser *p, const StmtDef *d, int line) {
    static const char *const methods[] = {"_OFF", "_STRETCH", "_SQUAREPIXELS", "OFF"};
    Stmt *st = px_new_stmt(ST_EXT, line);
    st->def = d;
    for (int i = 0; i < 4; i++)
        if (px_accept_kw(p, methods[i])) {
            st->mode = i + 1;
            break;
        }
    if (px_accept(p, TK_COMMA)) {
        px_expect_kw(p, "_SMOOTH");
        st->mode |= 8;
    }
    px_expect_end(p);
    return st;
}

static void sema_fullscreen(Sema *s, Stmt *st) { (void)s, (void)st; }

static void emit_fullscreen(Emitter *E, Stmt *st) {
    ex_line(E, RT("fullscreen") "(%d, %d);", st->mode & 7, st->mode >> 3);
}

/* _RGB32(red, green, blue [, alpha]) and _RGB32(intensity [, alpha]) */
static void type_rgb32(Sema *s, Expr *e) {
    if (e->nargs < 1 || e->nargs > 4)
        fatal_at(e->line, "_RGB32 takes 1 to 4 arguments, got %d", e->nargs);
    for (int i = 0; i < e->nargs; i++) {
        if (!e->args[i])
            fatal_at(e->line, "argument %d of _RGB32 is missing", i + 1);
        sx_expr(s, e->args[i]);
        sx_need_num(e->args[i], "_RGB32");
    }
    e->qt = COLOUR_QT;
    e->ct = CT_UINT;
}

/* PMAP(coordinate, option): qb64pe names the reference for a wrong count of
 * arguments (also none) and the place of a string argument
 * (conformance/errors/pmap_*). */
static void type_pmap(Sema *s, Expr *e) {
    static const char *const ord[] = {"1st", "2nd"};
    if (e->nargs != 2 || !e->args[0] || !e->args[1])
        fatal_at(e->line, "Incorrect number of arguments - Reference: %s", bi_reference("PMAP"));
    for (int i = 0; i < 2; i++) {
        sx_expr(s, e->args[i]);
        if (e->args[i]->qt == QT_STRING || e->args[i]->qt == QT_UDT)
            fatal_at(e->line, "%s function argument requires a number", ord[i]);
    }
    e->qt = QT_SINGLE;
    e->ct = CT_FLOAT;
}

/* _TITLE$ takes no argument, _TITLE one string: qb64pe's messages carry the
 * reference text and, for a number, "String required for sub"
 * (conformance/errors/title_*). */
static void type_title_get(Sema *s, Expr *e) {
    (void)s;
    if (e->nargs)
        fatal_at(e->line, "Incorrect number of arguments - Reference: _TITLE$");
    e->qt = QT_STRING;
    e->ct = qt_value_ctype(QT_STRING);
}

#define TITLE_SYNTAX "Syntax error - Reference: _TITLE text$"

static Stmt *parse_title(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    if (px_at_end(p) || px_cur(p)->kind == TK_COMMA)
        fatal_at(line, TITLE_SYNTAX);
    px_add_arg(s, px_expr(p));
    if (!px_at_end(p) && px_cur(p)->kind == TK_COMMA)
        fatal_at(line, TITLE_SYNTAX);
    px_expect_end(p);
    return s;
}

static void sema_title(Sema *s, Stmt *st) {
    sx_expr(s, st->args[0]);
    if (st->args[0]->qt != QT_STRING)
        fatal_at(st->line, "String required for sub");
}

#define ICON_SYNTAX "Syntax error - Reference: _ICON [mainImageHandle&[, smallImageHandle&]]"

/* _ICON [mainImageHandle&[, smallImageHandle&]]: mode bit 0 a main handle, bit 1 a small one;
 * a comma before the first, after the last or a third argument is qb64pe's syntax error. */
static Stmt *parse_icon(Parser *p, const StmtDef *d, int line) {
    Stmt *st = new_gfx_stmt(d, line, 2);
    if (px_at_end(p))
        return st;
    if (px_cur(p)->kind == TK_COMMA)
        fatal_at(line, ICON_SYNTAX);
    st->args[0] = px_expr(p);
    st->mode = 1;
    if (px_accept(p, TK_COMMA)) {
        if (px_at_end(p) || px_cur(p)->kind == TK_COMMA)
            fatal_at(line, ICON_SYNTAX);
        st->args[1] = px_expr(p);
        st->mode |= 2;
    }
    if (!px_at_end(p))
        fatal_at(line, ICON_SYNTAX);
    return st;
}

static void sema_icon(Sema *s, Stmt *st) {
    static const char *const ord[] = {"1st", "2nd"};
    for (int i = 0; i < 2; i++) {
        if (!st->args[i])
            continue;
        sx_expr(s, st->args[i]);
        if (st->args[i]->qt == QT_STRING)
            fatal_at(st->line, "%s sub argument requires a number", ord[i]);
        sx_need_num(st->args[i], "_ICON");
    }
}

static void emit_icon(Emitter *E, Stmt *st) { emit_call_kinds(E, st, "icon", "LL", "%d", st->mode); }

/* A function without arguments, and a statement without them, with qb64pe's messages for a
 * call that has some (conformance/errors/finishdrop_*, screenicon_*, screenx_arg,
 * windowhandle_arg, screenexists_arg). */
static void type_no_args(Sema *s, Expr *e) {
    (void)s;
    if (e->nargs)
        fatal_at(e->line, "Incorrect number of arguments - Reference: %s", e->bi->name);
    e->qt = e->bi->ret;
    e->ct = qt_value_ctype(e->bi->ret);
}

static Stmt *parse_no_args(Parser *p, const StmtDef *d, int line) {
    if (!px_at_end(p))
        fatal_at(line, "SUB does not require any arguments");
    return new_gfx_stmt(d, line, 0);
}

#define ACCEPTFILEDROP_SYNTAX "Syntax error - Reference: _ACCEPTFILEDROP [{On|Off}]"

/* _ACCEPTFILEDROP [{ON|OFF}]: mode 0 no word, 1 ON, 2 OFF */
static Stmt *parse_acceptfiledrop(Parser *p, const StmtDef *d, int line) {
    Stmt *st = px_new_stmt(ST_EXT, line);
    st->def = d;
    if (px_accept_kw(p, "ON"))
        st->mode = 1;
    else if (px_accept_kw(p, "OFF"))
        st->mode = 2;
    if (!px_at_end(p))
        fatal_at(line, ACCEPTFILEDROP_SYNTAX);
    return st;
}

static void sema_acceptfiledrop(Sema *s, Stmt *st) { (void)s, (void)st; }

static void emit_acceptfiledrop(Emitter *E, Stmt *st) { ex_line(E, RT("acceptfiledrop") "(%d);", st->mode); }

#define RESIZE_SYNTAX "Syntax error - Reference: _RESIZE [{ON|OFF}][, {_STRETCH|_SMOOTH}]"

/* _RESIZE [{ON|OFF}][, {_STRETCH|_SMOOTH}]: mode 0 no word, 1 ON, 2 OFF, and 4 _STRETCH,
 * 8 _SMOOTH (conformance/win_resize_forms.bas, conformance/errors/resize_*) */
static Stmt *parse_resize(Parser *p, const StmtDef *d, int line) {
    Stmt *st = px_new_stmt(ST_EXT, line);
    st->def = d;
    if (px_accept_kw(p, "ON"))
        st->mode = 1;
    else if (px_accept_kw(p, "OFF"))
        st->mode = 2;
    if (!px_at_end(p) && px_accept(p, TK_COMMA)) {
        if (px_accept_kw(p, "_STRETCH"))
            st->mode |= 4;
        else if (px_accept_kw(p, "_SMOOTH"))
            st->mode |= 8;
        else
            fatal_at(line, RESIZE_SYNTAX);
    }
    if (!px_at_end(p))
        fatal_at(line, RESIZE_SYNTAX);
    return st;
}

/* _RESIZE, _RESIZEWIDTH, _RESIZEHEIGHT, _SCALEDWIDTH and _SCALEDHEIGHT as functions
 * (conformance/errors/resize*_empty, scaled*_empty) */
static void type_resize(Sema *s, Expr *e) {
    if (e->has_args && !e->nargs)
        fatal_at(e->line, "Expected (...)");
    type_no_args(s, e);
}

/* The last four are no statements (conformance/errors/resizewidth_stmt). */
static Stmt *parse_not_statement(Parser *p, const StmtDef *d, int line) {
    (void)p, (void)d;
    fatal_at(line, "Syntax error");
}

static void sema_resize(Sema *s, Stmt *st) { (void)s, (void)st; }

static void emit_resize(Emitter *E, Stmt *st) { ex_line(E, RT("resize_set") "(%d, %d);", st->mode & 3, st->mode >> 2); }

/* _DROPPEDFILE$[(index&)], also written _DROPPEDFILE */
static void type_droppedfile(Sema *s, Expr *e) {
    if (e->nargs > 1 || (e->nargs && !e->args[0]))
        fatal_at(e->line, "Incorrect number of arguments - Reference: _DROPPEDFILE$ or _DROPPEDFILE$(index&)");
    if (e->nargs) {
        sx_expr(s, e->args[0]);
        if (e->args[0]->qt == QT_UDT)
            fatal_at(e->line, "User defined types in expressions are invalid");
        if (e->args[0]->qt == QT_STRING)
            fatal_at(e->line, "Number required for function");
    }
    e->passed = sx_args(s, &e->args, &e->nargs, e->bi->args, e->bi->name, e->line);
    e->qt = QT_STRING;
    e->ct = qt_value_ctype(QT_STRING);
}

/* _CLIPBOARD$ = text$ and _CLIPBOARDIMAGE = handle&; the entries without kw2 are the
 * keywords with no = (conformance/errors/clipboard_*, clipboardimage_*) */
static Stmt *parse_clipboard(Parser *p, const StmtDef *d, int line) {
    const char *ref = !strcmp(d->kw, "_CLIPBOARD$") ? "_CLIPBOARD$ = text$" : "_CLIPBOARDIMAGE = existingImageHandle&";
    Stmt *st = px_new_stmt(ST_EXT, line);
    st->def = d;
    if (!d->kw2 && !px_at_end(p) && px_cur(p)->kind == TK_LPAREN)
        fatal_at(line, "Incorrect number of arguments - Reference: %s", d->kw);
    if (!d->kw2 || px_at_end(p) || px_cur(p)->kind == TK_COMMA)
        fatal_at(line, "Syntax error - Reference: %s", ref);
    px_add_arg(st, px_expr(p));
    if (!px_at_end(p))
        fatal_at(line, "Syntax error - Reference: %s", ref);
    return st;
}

static void sema_clipboard(Sema *s, Stmt *st) {
    sx_expr(s, st->args[0]);
    if (st->args[0]->qt != QT_STRING)
        fatal_at(st->line, "String required for sub");
}

static void sema_clipboardimage(Sema *s, Stmt *st) {
    sx_expr(s, st->args[0]);
    if (st->args[0]->qt == QT_UDT)
        fatal_at(st->line, "User defined types in expressions are invalid");
    if (st->args[0]->qt == QT_STRING)
        fatal_at(st->line, "Number required for sub");
}

#define SCREENMOVE_SYNTAX "Syntax error - Reference: _SCREENMOVE x, y or _SCREENMOVE _Middle"

/* _SCREENMOVE [_MIDDLE] [x, y]: mode bit 0 _MIDDLE, bit 1 x and y. qb64pe compiles neither
 * and both as well, and each is error 5 when it runs (screenmove_forms). */
static Stmt *parse_screenmove(Parser *p, const StmtDef *d, int line) {
    Stmt *st = new_gfx_stmt(d, line, 2);
    if (px_accept_kw(p, "_MIDDLE"))
        st->mode = 1;
    if (px_at_end(p))
        return st;
    /* one comma outside parentheses, so "(1, 2)" is a syntax error and not a bad expression */
    int depth = 0, commas = 0;
    for (int i = 0;; i++) {
        TokKind k = px_peek(p, i)->kind;
        if (k == TK_EOF || k == TK_EOL || k == TK_COLON || px_is_kw(px_peek(p, i), "ELSE"))
            break;
        depth += (k == TK_LPAREN) - (k == TK_RPAREN);
        commas += k == TK_COMMA && depth == 0;
    }
    if (commas != 1 || px_cur(p)->kind == TK_COMMA)
        fatal_at(line, SCREENMOVE_SYNTAX);
    st->args[0] = px_expr(p);
    if (!px_accept(p, TK_COMMA) || px_at_end(p))
        fatal_at(line, SCREENMOVE_SYNTAX);
    st->args[1] = px_expr(p);
    st->mode |= 2;
    if (px_is_kw(px_cur(p), "_MIDDLE"))
        fatal_at(line, "Invalid variable name");
    px_expect_end(p);
    return st;
}

static void sema_screenmove(Sema *s, Stmt *st) {
    static const char *const ord[] = {"1st", "2nd"};
    for (int i = 0; i < 2; i++) {
        if (!st->args[i])
            continue;
        sx_expr(s, st->args[i]);
        if (st->args[i]->qt == QT_UDT)
            fatal_at(st->line, "User defined types in expressions are invalid");
        if (st->args[i]->qt == QT_STRING)
            fatal_at(st->line, "%s sub argument requires a number", ord[i]);
    }
}

static void emit_screenmove(Emitter *E, Stmt *st) { emit_call_kinds(E, st, "screenmove", "LL", "%d", st->mode); }

static void emit_rgb32(StrBuf *b, Expr *e) {
    sb_printf(b, QBOOSTER_RT_PREFIX "rgb32_%d(", e->nargs);
    for (int i = 0; i < e->nargs; i++) {
        if (i)
            sb_puts(b, ", ");
        ex_as(b, e->args[i], 'L');
    }
    sb_putc(b, ')');
}

/* Arguments matched to parameters by position (the optional ones are trailing,
 * not skipped from the left as sx_args does): normalises *args to one entry
 * per parameter and returns the passed mask. */
static int positional_args(Sema *s, Expr ***pargs, int *pn, const char *kinds, const char *what, int line) {
    int n = *pn, max = kinds_max(kinds), passed = 0, bit = 0;
    if (n > max)
        fatal_at(line, "%s takes at most %d arguments, got %d", what, max, n);
    Expr **out = xcalloc((size_t)max, sizeof *out);
    for (int k = 0; k < max; k++) {
        int opt = kinds[k] >= 'a' && kinds[k] <= 'z';
        Expr *a = k < n ? (*pargs)[k] : NULL;
        if (a) {
            sx_expr(s, a);
            if (kinds[k] == 'S' || kinds[k] == 's')
                sx_need_str(a, what);
            else
                sx_need_num(a, what);
        } else if (!opt) {
            fatal_at(line, "argument %d of %s is missing", k + 1, what);
        }
        if (opt) {
            if (a)
                passed |= 1 << bit;
            bit++;
        }
        out[k] = a;
    }
    *pargs = out;
    *pn = max;
    return passed;
}

/* _LOADIMAGE(file$ [, mode [, requirements$]]) */
static void type_loadimage(Sema *s, Expr *e) {
    e->passed = positional_args(s, &e->args, &e->nargs, "Sls", "_LOADIMAGE", e->line);
    e->qt = QT_LONG;
    e->ct = CT_INT;
}

/* _LOADFONT(file$, size& [, requirements$] [, index&]) (id.specialformat ?,?[,[?][,[?]]]):
 * positional, as libqb's passed mask: 1 = requirements, 2 = index */
static void type_loadfont(Sema *s, Expr *e) {
    e->passed = positional_args(s, &e->args, &e->nargs, "SLsl", "_LOADFONT", e->line);
    e->qt = QT_LONG;
    e->ct = CT_INT;
}

/* _MAPUNICODE unicode TO ascii (id.specialformat ?{To}?) */
static Stmt *parse_mapunicode(Parser *p, const StmtDef *d, int line) {
    Stmt *st = new_gfx_stmt(d, line, 2);
    st->args[0] = px_expr(p);
    px_expect_kw(p, "TO");
    st->args[1] = px_expr(p);
    px_expect_end(p);
    return st;
}

static void sema_mapunicode(Sema *s, Stmt *st) { sema_given(s, st, -1); }

static void emit_mapunicode(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, RT("mapunicode") "(");
    put_arg(&b, st->args[0], 'L');
    sb_puts(&b, ", ");
    put_arg(&b, st->args[1], 'L');
    sb_puts(&b, ");");
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

/* _SAVEIMAGE file$ [, image [, requirements$]] */
static void sema_saveimage(Sema *s, Stmt *st) {
    st->mode = positional_args(s, &st->args, &st->nargs, "Sls", "_SAVEIMAGE", st->line);
}

/* _PRINTMODE {_FILLBACKGROUND | _KEEPBACKGROUND | _ONLYBACKGROUND} [, image]
 * The three keywords exist only here; qb64pe rejects them elsewhere with
 * "Invalid variable name" and rejects any other first argument with a syntax
 * error (conformance/errors/gfx_printmode_*). st->mode: the mode number of
 * qbrt_printmode times 2, plus 1 when an image is given. */
static Stmt *parse_printmode(Parser *p, const StmtDef *d, int line) {
    static const char *const kws[] = {"_FILLBACKGROUND", "_KEEPBACKGROUND", "_ONLYBACKGROUND"};
    Stmt *st = new_gfx_stmt(d, line, 1);
    int k;
    for (k = 0; k < 3; k++)
        if (px_accept_kw(p, kws[k]))
            break;
    if (k == 3)
        fatal_at(line, "_PRINTMODE needs _FILLBACKGROUND, _KEEPBACKGROUND or _ONLYBACKGROUND, found %s",
                 px_tok_desc(px_cur(p)));
    st->mode = (k + 1) * 2;
    if (px_accept(p, TK_COMMA)) {
        st->args[0] = px_expr(p);
        st->mode |= 1;
    }
    px_expect_end(p);
    return st;
}

static void sema_printmode(Sema *s, Stmt *st) { sema_given(s, st, -1); }

static void emit_printmode(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_printf(&b, RT("printmode") "(%d, ", st->mode >> 1);
    put_arg(&b, st->args[0], 'L');
    sb_printf(&b, ", %d);", st->mode & 1);
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

/* WIDTH [columns] [, [rows] [, ...]] and WIDTH #file [, columns] (qbsub_width;
 * conformance/console_width, console_width_file). Mode bit 4 is the #file form. */
static Stmt *parse_width(Parser *p, const StmtDef *d, int line) {
    if (!px_accept(p, TK_HASH))
        return parse_optional_args(p, d, line, 4);
    Stmt *st = new_gfx_stmt(d, line, 4);
    st->args[0] = px_expr(p);
    st->mode = 1 | 16;
    for (int i = 1; i < 4 && px_accept(p, TK_COMMA); i++) {
        st->args[i] = px_expr(p);
        st->mode |= i == 1 ? 2 : 0;
    }
    px_expect_end(p);
    return st;
}

static void sema_width(Sema *s, Stmt *st) { sema_given(s, st, -1); }

static void emit_width(Emitter *E, Stmt *st) {
    if (st->mode & 16)
        emit_call_kinds(E, st, "width_file", "LL", "%d", st->mode & 15);
    else
        emit_call_kinds(E, st, "width_set", "LLLL", "%d", st->mode & 15);
}

/* VIEW PRINT [top TO bottom] */
static Stmt *parse_view_print(Parser *p, const StmtDef *d, int line) {
    Stmt *st = new_gfx_stmt(d, line, 2);
    if (!px_at_end(p)) {
        st->args[0] = px_expr(p);
        px_expect_kw(p, "TO");
        st->args[1] = px_expr(p);
        st->mode = 3;
    }
    px_expect_end(p);
    return st;
}

static void sema_view_print(Sema *s, Stmt *st) { sema_given(s, st, -1); }

static void emit_view_print(Emitter *E, Stmt *st) { emit_call_kinds(E, st, "view_print", "LL", "%d", st->mode); }

#define VIEW_SYNTAX "Syntax error - Reference: VIEW [SCREEN] (column1, row1)-(column2, row2)[, color][, border]"
#define WINDOW_SYNTAX "Syntax error - Reference: WINDOW [[SCREEN] (x1!, y1!) - (x2!, y2!)]"
#define PRESET_SYNTAX "Syntax error - Reference: PRESET [STEP](column%, row%)[, colorAttribute]"

/* One token of a statement's fixed syntax, or qb64pe's syntax error for it. */
static void need_tok(Parser *p, TokKind k, int line, const char *syntax) {
    if (!px_accept(p, k))
        fatal_at(line, "%s", syntax);
}

/* (x1, y1) - (x2, y2) into args[first] to args[first + 3]; no STEP */
static void parse_corners(Parser *p, Stmt *st, int first, const char *syntax) {
    need_tok(p, TK_LPAREN, st->line, syntax);
    st->args[first] = px_expr(p);
    need_tok(p, TK_COMMA, st->line, syntax);
    st->args[first + 1] = px_expr(p);
    need_tok(p, TK_RPAREN, st->line, syntax);
    if (!is_minus(px_cur(p)))
        fatal_at(st->line, "%s", syntax);
    px_advance(p);
    need_tok(p, TK_LPAREN, st->line, syntax);
    st->args[first + 2] = px_expr(p);
    need_tok(p, TK_COMMA, st->line, syntax);
    st->args[first + 3] = px_expr(p);
    need_tok(p, TK_RPAREN, st->line, syntax);
}

/* VIEW [[SCREEN] (x1, y1)-(x2, y2) [, [fill] [, border]]] (qbg_sub_view):
 * args x1 y1 x2 y2 fill border; mode: its passed mask (1 the rectangle,
 * 2 SCREEN, 4 fill, 8 border). SCREEN needs the rectangle, a comma needs
 * what follows it (conformance/errors/view_*). */
static Stmt *parse_view(Parser *p, const StmtDef *d, int line) {
    Stmt *st = new_gfx_stmt(d, line, 6);
    int screen = px_accept_kw(p, "SCREEN");
    if (screen || !px_at_end(p)) {
        parse_corners(p, st, 0, VIEW_SYNTAX);
        st->mode = 1 | (screen ? 2 : 0);
        if (px_accept(p, TK_COMMA)) {
            if (px_cur(p)->kind != TK_COMMA) {
                if (px_at_end(p))
                    fatal_at(line, VIEW_SYNTAX);
                st->args[4] = px_expr(p);
                st->mode |= 4;
            }
            if (px_accept(p, TK_COMMA)) {
                if (px_at_end(p))
                    fatal_at(line, VIEW_SYNTAX);
                st->args[5] = px_expr(p);
                st->mode |= 8;
            }
        }
    }
    if (!px_at_end(p))
        fatal_at(line, VIEW_SYNTAX);
    return st;
}

static void sema_view(Sema *s, Stmt *st) { sema_given(s, st, -1); }

static void emit_view(Emitter *E, Stmt *st) { emit_call_kinds(E, st, "view", "LLLLUU", "%d", st->mode); }

/* WINDOW [[SCREEN] (x1, y1)-(x2, y2)] (qbg_sub_window): args x1 y1 x2 y2;
 * mode: 1 the rectangle, 2 SCREEN. */
static Stmt *parse_window(Parser *p, const StmtDef *d, int line) {
    Stmt *st = new_gfx_stmt(d, line, 4);
    int screen = px_accept_kw(p, "SCREEN");
    if (screen || !px_at_end(p)) {
        parse_corners(p, st, 0, WINDOW_SYNTAX);
        st->mode = 1 | (screen ? 2 : 0);
    }
    if (!px_at_end(p))
        fatal_at(line, WINDOW_SYNTAX);
    return st;
}

/* PRESET [STEP](x, y) [, colour]: PSET's form, with qb64pe's own syntax error */
static Stmt *parse_preset(Parser *p, const StmtDef *d, int line) {
    Stmt *st = new_gfx_stmt(d, line, 3);
    if (px_accept_kw(p, "STEP"))
        st->mode |= 1;
    need_tok(p, TK_LPAREN, line, PRESET_SYNTAX);
    st->args[0] = px_expr(p);
    need_tok(p, TK_COMMA, line, PRESET_SYNTAX);
    st->args[1] = px_expr(p);
    need_tok(p, TK_RPAREN, line, PRESET_SYNTAX);
    if (px_accept(p, TK_COMMA)) {
        if (px_at_end(p))
            fatal_at(line, "%s", PRESET_SYNTAX);
        st->args[2] = px_expr(p);
        st->mode |= 2;
    }
    if (!px_at_end(p))
        fatal_at(line, "%s", PRESET_SYNTAX);
    return st;
}

static void sema_window(Sema *s, Stmt *st) { sema_given(s, st, -1); }

static void emit_window(Emitter *E, Stmt *st) { emit_call_kinds(E, st, "window", "RRRR", "%d", st->mode); }

/* _CONSOLECURSOR {_SHOW | _HIDE} [, size]: mode bit 0 is _SHOW, bit 1 a given size */
static Stmt *parse_consolecursor(Parser *p, const StmtDef *d, int line) {
    Stmt *st = new_gfx_stmt(d, line, 1);
    if (px_accept_kw(p, "_SHOW"))
        st->mode = 1;
    else if (!px_accept_kw(p, "_HIDE"))
        fatal_at(line, "_CONSOLECURSOR needs _SHOW or _HIDE, found %s", px_tok_desc(px_cur(p)));
    if (px_accept(p, TK_COMMA)) {
        st->args[0] = px_expr(p);
        st->mode |= 2;
    }
    px_expect_end(p);
    return st;
}

static void sema_consolecursor(Sema *s, Stmt *st) { sema_given(s, st, -1); }

static void emit_consolecursor(Emitter *E, Stmt *st) {
    emit_call_kinds(E, st, "console_cursor", "L", "%d", st->mode);
}

/* _CONTROLCHR {ON | OFF} */
static Stmt *parse_controlchr(Parser *p, const StmtDef *d, int line) {
    Stmt *st = px_new_stmt(ST_EXT, line);
    st->def = d;
    if (px_accept_kw(p, "OFF"))
        st->mode = 1;
    else if (!px_accept_kw(p, "ON"))
        fatal_at(line, "_CONTROLCHR needs ON or OFF, found %s", px_tok_desc(px_cur(p)));
    px_expect_end(p);
    return st;
}

static void sema_controlchr(Sema *s, Stmt *st) { (void)s, (void)st; }

static void emit_controlchr(Emitter *E, Stmt *st) { ex_line(E, RT("controlchr_set") "(%d);", st->mode); }

/* VARPTR$(variable): the 3 byte string DRAW and PLAY read with "=" and X (runtime/gfx/qbrt_draw.c).
 * qb64pe takes a numeric variable or a variable-length string or element of
 * one (the elements of any other array are "VARPTR$ only accepts variable-length
 * string arrays"); anything else that is not a variable is "Expected reference to
 * a variable/array" (conformance/errors/varptr_*). */
static void type_varptr_str(Sema *s, Expr *e) {
    if (e->nargs != 1 || !e->args[0])
        fatal_at(e->line, "Incorrect number of arguments - Reference: VARPTR(variable_name[(reference_index%%)])");
    Expr *a = e->args[0];
    sx_expr(s, a);
    if ((a->kind == EX_VAR || a->kind == EX_INDEX) && a->var && a->var->kind == VK_PARAM)
        fatal_at(e->line, "VARPTR$ of a SUB or FUNCTION parameter is not supported: qb64pe cannot compile it");
    if ((a->kind == EX_VAR || a->kind == EX_INDEX) && a->var && a->var->kind == VK_RESULT)
        fatal_at(e->line, "VARPTR$ of a FUNCTION result is not supported");
    if (a->kind == EX_FIELD)
        fatal_at(e->line, "VARPTR$ of a TYPE element is not supported: qb64pe gives the offset of the TYPE variable, not of the element");
    int elem = a->kind == EX_INDEX;
    int ref = (a->kind == EX_VAR && a->var && a->var->kind != VK_CONST) || elem;
    if (!ref)
        fatal_at(e->line, "Expected reference to a variable/array");
    if (elem && (a->qt != QT_STRING || a->fixlen))
        fatal_at(e->line, "VARPTR$ only accepts variable-length string arrays");
    if (a->qt == QT_UDT)
        fatal_at(e->line, "VARPTR$ of a TYPE value is not supported");
    a->var->varptr = 1;
    e->qt = QT_STRING;
    e->ct = CT_STR;
}

/* The type byte VARPTR$ puts first: 1 BYTE, 2 INTEGER, 3 STRING, 4 SINGLE, 5
 * _INTEGER64 and _OFFSET, 6 _FLOAT, 8 DOUBLE, 20 LONG, 64 + n _BIT * n (64
 * for n = 64), plus 128 for _UNSIGNED (varptr_bit) */
static int varptr_type_byte(QType t) {
    int code;
    if (t == QT_STRING)
        return 3;
    if (qt_is_float(t))
        code = t == QT_SINGLE ? 4 : t == QT_DOUBLE ? 8 : 6;
    else if (qt_is_bit(t))
        code = 64 + (qt_bits(t) & 63);
    else
        code = qt_bits(t) == 8 ? 1 : qt_bits(t) == 16 ? 2 : qt_bits(t) == 32 ? 20 : 5;
    return code + (qt_is_unsigned(t) ? 128 : 0);
}

static void emit_varptr_str(StrBuf *b, Expr *e) {
    Expr *a = e->args[0];
    sb_printf(b, RT("varptr_str") "(%d, (void *)", varptr_type_byte(a->qt));
    if (a->qt != QT_STRING) {
        sb_putc(b, '&');
        ex_lvalue(b, a);
        sb_puts(b, ", 0)");
    } else if (a->fixlen) {
        ex_fixstr_ptr(b, a);
        sb_printf(b, ", %d)", a->fixlen);
    } else {
        ex_lvalue(b, a);
        sb_puts(b, ", 0)");
    }
}

const Builtin gfx_funcs[] = {
    {"VARPTR$", NULL, "", QT_STRING, 0, type_varptr_str, emit_varptr_str, 0},
    {"_NEWIMAGE", "newimage", "LLl", QT_LONG, 0, NULL, NULL, 0},
    {"_DEST", "dest_get", "", QT_LONG, 1, NULL, NULL, 0},
    {"_SOURCE", "source_get", "", QT_LONG, 1, NULL, NULL, 0},
    {"_CONSOLE", "console", "", QT_LONG, 1, NULL, NULL, 0},
    {"_CONTROLCHR", "controlchr", "", QT_LONG, 1, NULL, NULL, 0},
    {"_LOGMINLEVEL", "logminlevel", "", QT_LONG, 1, NULL, NULL, 0},
    {"_CONSOLEINPUT", "consoleinput", "", QT_LONG, 1, NULL, NULL, 0},
    {"_CINP", "cinp", "", QT_LONG, 1, NULL, NULL, 0},
    {"_DISPLAY", "display_get", "", QT_LONG, 1, NULL, NULL, 0},
    {"_AUTODISPLAY", "autodisplay_get", "", QT_LONG, 1, NULL, NULL, 0},
    {"_FULLSCREEN", "fullscreen_get", "", QT_LONG, 1, NULL, NULL, 0},
    {"_TITLE$", "title_get", "", QT_STRING, 1, type_title_get, NULL, 0},
    {"_DESKTOPWIDTH", "desktopwidth", "", QT_LONG, 1, NULL, NULL, 0},
    {"_DESKTOPHEIGHT", "desktopheight", "", QT_LONG, 1, NULL, NULL, 0},
    {"_ACCEPTFILEDROP", "acceptfiledrop_get", "", QT_LONG, 1, type_no_args, NULL, 0},
    {"_TOTALDROPPEDFILES", "totaldroppedfiles", "", QT_LONG, 1, type_no_args, NULL, 0},
    {"_DROPPEDFILE$", "droppedfile", "l", QT_STRING, 1, type_droppedfile, NULL, 0},
    {"_DROPPEDFILE", "droppedfile", "l", QT_STRING, 1, type_droppedfile, NULL, 0},
    {"_SCREENX", "screenx", "", QT_LONG, 1, type_no_args, NULL, 0},
    {"_SCREENY", "screeny", "", QT_LONG, 1, type_no_args, NULL, 0},
    {"_WINDOWHANDLE", "windowhandle", "", QT_UOFFSET, 1, type_no_args, NULL, 0},
    {"_SCREENICON", "screenicon_get", "", QT_LONG, 1, type_no_args, NULL, 0},
    {"_SCREENEXISTS", "screenexists", "", QT_LONG, 1, type_no_args, NULL, 0},
    {"_RESIZE", "resize_get", "", QT_LONG, 1, type_resize, NULL, 0},
    {"_RESIZEWIDTH", "resizewidth", "", QT_LONG, 1, type_resize, NULL, 0},
    {"_RESIZEHEIGHT", "resizeheight", "", QT_LONG, 1, type_resize, NULL, 0},
    {"_SCALEDWIDTH", "scaledwidth", "", QT_LONG, 1, type_resize, NULL, 0},
    {"_SCALEDHEIGHT", "scaledheight", "", QT_LONG, 1, type_resize, NULL, 0},
    {"_CLIPBOARD$", "clipboard", "", QT_STRING, 1, type_no_args, NULL, 0},
    {"_CLIPBOARDIMAGE", "clipboardimage", "", QT_LONG, 1, type_no_args, NULL, 0},
    {"_SMOOTH", "smooth_get", "", QT_LONG, 1, NULL, NULL, 0},
    {"_EXIT", "exit_get", "", QT_LONG, 1, NULL, NULL, 0},
    {"_MOUSEINPUT", "mouseinput", "", QT_LONG, 1, NULL, NULL, 0},
    {"_MOUSEX", "mousex", "", QT_SINGLE, 1, NULL, NULL, 0},
    {"_MOUSEY", "mousey", "", QT_SINGLE, 1, NULL, NULL, 0},
    {"_WIDTH", "width", "l", QT_LONG, 1, NULL, NULL, 0},
    {"_HEIGHT", "height", "l", QT_LONG, 1, NULL, NULL, 0},
    {"_PIXELSIZE", "pixelsize", "l", QT_LONG, 1, NULL, NULL, 0},
    {"_BLEND", "blend_get", "l", QT_LONG, 1, NULL, NULL, 0},
    {"_FONT", "font_get", "l", QT_LONG, 1, NULL, NULL, 0},
    {"_PRINTMODE", "printmode_get", "l", QT_LONG, 1, NULL, NULL, 0},
    {"_FONTWIDTH", "fontwidth", "l", QT_LONG, 1, NULL, NULL, 0},
    {"_FONTHEIGHT", "fontheight", "l", QT_LONG, 1, NULL, NULL, 0},
    {"_MAPUNICODE", "mapunicode_get", "L", QT_LONG, 0, NULL, NULL, 0},
    {"_LOADFONT", "loadfont", "SLsl", QT_LONG, 0, type_loadfont, NULL, 0},
    {"_COPYIMAGE", "copyimage", "Ll", QT_LONG, 0, NULL, NULL, 0},
    {"_DEFAULTCOLOR", "defaultcolor", "l", COLOUR_QT, 1, NULL, NULL, 0},
    {"_BACKGROUNDCOLOR", "backgroundcolor", "l", COLOUR_QT, 1, NULL, NULL, 0},
    {"POINT", "point", "Rr", QT_DOUBLE, 0, NULL, NULL, 0},
    {"PMAP", "pmap", "RL", QT_SINGLE, 1, type_pmap, NULL, 0},
    {"CSRLIN", "csrlin", "", QT_LONG, 1, NULL, NULL, 0},
    {"POS", "pos", "L", QT_LONG, 0, NULL, NULL, 0},
    {"SCREEN", "screen_fn", "LLl", QT_ULONG, 0, NULL, NULL, 0},
    {"_LOADIMAGE", "loadimage", "Sls", QT_LONG, 0, type_loadimage, NULL, 0},
    {"_PALETTECOLOR", "palettecolor", "Ll", QT_LONG, 0, NULL, NULL, 0},
    {"_RGB", "rgb", "LLLl", COLOUR_QT, 0, NULL, NULL, 0},
    {"_RGBA", "rgba", "LLLLl", COLOUR_QT, 0, NULL, NULL, 0},
    {"_RGB32", NULL, "", COLOUR_QT, 0, type_rgb32, emit_rgb32, 0},
    {"_RGBA32", "rgba32", "LLLL", COLOUR_QT, 0, NULL, NULL, 0},
    {"_RED32", "red32", "Q", QT_LONG, 0, NULL, NULL, 0},
    {"_GREEN32", "green32", "Q", QT_LONG, 0, NULL, NULL, 0},
    {"_BLUE32", "blue32", "Q", QT_LONG, 0, NULL, NULL, 0},
    {"_ALPHA32", "alpha32", "Q", QT_LONG, 0, NULL, NULL, 0},
    {0},
};

const StmtDef gfx_stmts[] = {
    {"_DEST", NULL, "dest", "L", NULL, NULL, NULL},
    {"_SOURCE", NULL, "source", "L", NULL, NULL, NULL},
    {"_FREEIMAGE", NULL, "freeimage", "l", NULL, NULL, NULL},
    {"_BLEND", NULL, "blend", "l", NULL, NULL, NULL},
    {"_DONTBLEND", NULL, "dontblend", "l", NULL, NULL, NULL},
    {"_FONT", NULL, "font_set", "Ll", NULL, NULL, NULL},
    {"_FREEFONT", NULL, "freefont", "L", NULL, NULL, NULL},
    {"_MAPUNICODE", NULL, NULL, NULL, parse_mapunicode, sema_mapunicode, emit_mapunicode},
    {"_PRINTMODE", NULL, NULL, NULL, parse_printmode, sema_printmode, emit_printmode},
    {"_CONSOLE", NULL, NULL, NULL, parse_console, sema_console, emit_console},
    {"_PALETTECOLOR", NULL, "palettecolor_set", "LLl", NULL, NULL, NULL},
    {"_COPYPALETTE", NULL, NULL, NULL, parse_copypalette, sema_copypalette, emit_copypalette},
    {"PALETTE", NULL, NULL, NULL, parse_palette, sema_palette, emit_palette},
    {"_CONSOLECURSOR", NULL, NULL, NULL, parse_consolecursor, sema_consolecursor, emit_consolecursor},
    {"_CONSOLETITLE", NULL, "console_title", "S", NULL, NULL, NULL},
    {"_CONSOLEFONT", NULL, "console_font", "SL", NULL, NULL, NULL},
    {"_CONTROLCHR", NULL, NULL, NULL, parse_controlchr, sema_controlchr, emit_controlchr},
    {"_ECHO", NULL, "echo", "S", NULL, NULL, NULL},
    {"_LOGTRACE", NULL, "log_message", "S", NULL, NULL, NULL},
    {"_LOGINFO", NULL, "log_message", "S", NULL, NULL, NULL},
    {"_LOGWARN", NULL, "log_message", "S", NULL, NULL, NULL},
    {"_LOGERROR", NULL, "log_message", "S", NULL, NULL, NULL},
    {"WIDTH", NULL, NULL, NULL, parse_width, sema_width, emit_width},
    {"VIEW", "PRINT", NULL, NULL, parse_view_print, sema_view_print, emit_view_print},
    {"VIEW", NULL, NULL, NULL, parse_view, sema_view, emit_view},
    {"WINDOW", NULL, NULL, NULL, parse_window, sema_window, emit_window},
    {"SCREEN", NULL, NULL, NULL, parse_screen, sema_screen, emit_screen},
    {"PCOPY", NULL, "pcopy", "LL", NULL, NULL, NULL},
    {"_DISPLAY", NULL, "display", "", NULL, NULL, NULL},
    {"_AUTODISPLAY", NULL, "autodisplay", "", NULL, NULL, NULL},
    {"_FULLSCREEN", NULL, NULL, NULL, parse_fullscreen, sema_fullscreen, emit_fullscreen},
    {"_SCREENSHOW", NULL, "screenshow", "", NULL, NULL, NULL},
    {"_TITLE", NULL, "title", "S", parse_title, sema_title, NULL},
    {"_ICON", NULL, NULL, NULL, parse_icon, sema_icon, emit_icon},
    {"_ACCEPTFILEDROP", NULL, NULL, NULL, parse_acceptfiledrop, sema_acceptfiledrop, emit_acceptfiledrop},
    {"_RESIZE", NULL, NULL, NULL, parse_resize, sema_resize, emit_resize},
    {"_RESIZEWIDTH", NULL, NULL, NULL, parse_not_statement, NULL, NULL},
    {"_RESIZEHEIGHT", NULL, NULL, NULL, parse_not_statement, NULL, NULL},
    {"_SCALEDWIDTH", NULL, NULL, NULL, parse_not_statement, NULL, NULL},
    {"_SCALEDHEIGHT", NULL, NULL, NULL, parse_not_statement, NULL, NULL},
    {"_FINISHDROP", NULL, "finishdrop", "", parse_no_args, NULL, NULL},
    {"_SCREENMOVE", NULL, NULL, NULL, parse_screenmove, sema_screenmove, emit_screenmove},
    {"_SCREENICON", NULL, "screenicon", "", parse_no_args, NULL, NULL},
    {"_CLIPBOARD$", "=", "clipboard_set", "S", parse_clipboard, sema_clipboard, NULL},
    {"_CLIPBOARD$", NULL, NULL, NULL, parse_clipboard, NULL, NULL},
    {"_CLIPBOARDIMAGE", "=", "clipboardimage_set", "L", parse_clipboard, sema_clipboardimage, NULL},
    {"_CLIPBOARDIMAGE", NULL, NULL, NULL, parse_clipboard, NULL, NULL},
    {"_MOUSESHOW", NULL, "mouseshow", "", NULL, NULL, NULL},
    {"_SAVEIMAGE", NULL, "saveimage", "Sls", NULL, sema_saveimage, NULL},
    {"PSET", NULL, NULL, NULL, parse_pset, sema_pset, emit_pset},
    {"PRESET", NULL, NULL, NULL, parse_preset, sema_pset, emit_preset},
    {"LINE", NULL, NULL, NULL, parse_line, sema_line, emit_line},
    {"CIRCLE", NULL, NULL, NULL, parse_circle, sema_circle, emit_circle},
    {"PAINT", NULL, NULL, NULL, parse_paint, sema_paint, emit_paint},
    {"DRAW", NULL, "draw", "S", NULL, NULL, NULL},
    {"COLOR", NULL, NULL, NULL, parse_color, sema_color, emit_color},
    {"CLS", NULL, NULL, NULL, parse_cls, sema_cls, emit_cls},
    {"LOCATE", NULL, NULL, NULL, parse_locate, sema_locate, emit_locate},
    {"_PRINTSTRING", NULL, NULL, NULL, parse_printstring, sema_printstring, emit_printstring},
    {"_PUTIMAGE", NULL, NULL, NULL, parse_putimage, sema_putimage, emit_putimage},
    {0},
};
