/* Sound: BEEP, SOUND, PLAY and PLAY(n) (runtime/snd/qbrt_psg.c; conformance/sound_*.bas,
 * docs/adr/1339-*.md), and raw sound: _SNDRATE, _SNDRAW, _SNDRAWLEN, _SNDRAWDONE on the default queue
 * (runtime/snd/qbrt_snd.c; conformance/snd_raw.bas; ADR-0005). Handles from
 * _SNDOPENRAW are not supported. */
#include "ext.h"
#include "names.h"

#include <stdlib.h>

const Builtin snd_funcs[] = {
    {"PLAY", "play_func", "l", QT_DOUBLE, 1, NULL, NULL, 0},
    {"_SNDRATE", "sndrate", "", QT_LONG, 1, NULL, NULL, 0},
    {"_SNDRAWLEN", "sndrawlen", "", QT_DOUBLE, 1, NULL, NULL, 0},
    {0},
};

/* _SNDRAW left [, right]: one sample for both channels, or one per channel. */
static void sema_sndraw(Sema *s, Stmt *st) {
    if (st->nargs > 2)
        fatal_at(st->line, "_SNDRAW with a handle is not supported");
    st->mode = sx_args(s, &st->args, &st->nargs, "Rr", "_SNDRAW", st->line);
}

static void emit_sndraw(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, st->args[1] ? RT("sndraw") "(" : RT("sndraw_mono") "(");
    ex_as(&b, st->args[0], 'R');
    if (st->args[1]) {
        sb_puts(&b, ", ");
        ex_as(&b, st->args[1], 'R');
    }
    sb_puts(&b, ");");
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

/* SOUND [frequency, duration [, volume] [, pan] [, waveform] [, parameter] [, voice]] [WAIT | RESUME]:
 * the arguments keep their positions (an omitted one is NULL); mode is the option (1 WAIT, 2
 * RESUME) in its second byte and, in its first, the bits sub_sound's passed mask carries. */
static Stmt *parse_sound(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    int option = 0;
    if (!px_at_end(p) && !px_is_kw(px_cur(p), "WAIT") && !px_is_kw(px_cur(p), "RESUME")) {
        for (;;) {
            if (px_cur(p)->kind == TK_COMMA)
                px_add_arg(s, NULL);
            else
                px_add_arg(s, px_expr(p));
            if (!px_accept(p, TK_COMMA))
                break;
        }
    }
    if (px_accept_kw(p, "WAIT"))
        option = 1;
    else if (px_accept_kw(p, "RESUME"))
        option = 2;
    px_expect_end(p);
    s->mode = option << 8;
    return s;
}

static void sema_sound(Sema *s, Stmt *st) {
    int passed = 0;
    if (st->nargs > 7)
        fatal_at(st->line, "SOUND takes at most 7 arguments");
    if (st->nargs == 1)
        fatal_at(st->line, "expected ',' after the frequency of SOUND");
    if (st->nargs && (!st->args[0] || !st->args[1]))
        fatal_at(st->line, "SOUND needs a frequency and a duration");
    for (int i = 0; i < st->nargs; i++) {
        if (!st->args[i])
            continue;
        sx_expr(s, st->args[i]);
        sx_need_num(st->args[i], "SOUND");
        passed |= i == 0 ? 1 : (i == 1 ? 0 : 1 << (i - 1));
    }
    st->mode |= passed;
}

static void emit_sound(Emitter *E, Stmt *st) {
    static const char kind[7] = {'R', 'R', 'R', 'R', 'L', 'R', 'L'};
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, RT("sound") "(");
    for (int i = 0; i < 7; i++) {
        if (i < st->nargs && st->args[i])
            ex_as(&b, st->args[i], kind[i]);
        else
            sb_puts(&b, "0");
        sb_puts(&b, ", ");
    }
    sb_printf(&b, "%d, %d);", st->mode >> 8, st->mode & 0xff);
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

/* PLAY a$ [, b$ [, c$ [, d$]]]: the strings of voices 0 to 3; a string of voices 1 to 3 may be omitted between commas.
 * mode is sub_play's passed mask: 1 for b$, 2 for c$, 4 for d$. */
static Stmt *parse_play(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    for (;;) {
        if (px_cur(p)->kind == TK_COMMA || px_at_end(p))
            fatal_at(line, "PLAY needs a string");
        px_add_arg(s, px_expr(p));
        if (!px_accept(p, TK_COMMA))
            break;
        while (px_cur(p)->kind == TK_COMMA) {
            px_add_arg(s, NULL);
            px_accept(p, TK_COMMA);
        }
    }
    px_expect_end(p);
    return s;
}

static void sema_play(Sema *s, Stmt *st) {
    if (st->nargs > 4)
        fatal_at(st->line, "PLAY takes at most 4 strings");
    st->mode = 0;
    for (int i = 0; i < st->nargs; i++) {
        if (!st->args[i])
            continue;
        sx_expr(s, st->args[i]);
        sx_need_str(st->args[i], "PLAY");
        if (i)
            st->mode |= 1 << (i - 1);
    }
}

static void emit_play(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, RT("play") "(");
    for (int i = 0; i < 4; i++) {
        if (i < st->nargs && st->args[i])
            ex_as(&b, st->args[i], 'S');
        else
            sb_puts(&b, "NULL");
        sb_puts(&b, ", ");
    }
    sb_printf(&b, "%d);", st->mode);
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

/* _WAVE voice, array() [, frames]: the array is a _BYTE array written as NAME or NAME() */
static void sema_wave(Sema *s, Stmt *st) {
    if (st->nargs < 2 || st->nargs > 3 || !st->args[0] || !st->args[1] || (st->nargs == 3 && !st->args[2]))
        fatal_at(st->line, "_WAVE needs a voice, a _BYTE array and optionally a frame count");
    sx_expr(s, st->args[0]);
    sx_need_num(st->args[0], "_WAVE");
    Expr *a = st->args[1];
    if (a->kind == EX_CALL && a->nargs == 0)
        a->kind = EX_VAR;
    if (a->kind != EX_VAR)
        fatal_at(st->line, "_WAVE needs a _BYTE array name");
    Var *v = sx_array(s, a, "_WAVE");
    if (v->type != QT_BYTE)
        fatal_at(st->line, "Expected _BYTE array name");
    if (st->nargs == 3) {
        sx_expr(s, st->args[2]);
        sx_need_num(st->args[2], "_WAVE");
    }
}

static void emit_wave(Emitter *E, Stmt *st) {
    Var *v = st->args[1]->var;
    StrBuf b;
    ex_hold(E, (const ExHold[]){{st->nargs == 3 ? st->args[2] : NULL, 0, 1}, {st->args[0], 0, 1}}, 2, 0);
    sb_init(&b);
    sb_puts(&b, RT("wave") "(");
    ex_as(&b, st->args[0], 'L');
    sb_puts(&b, ", ");
    ex_array(&b, v);
    sb_puts(&b, "->data, " RT("arr_bytes") "(");
    ex_array(&b, v);
    sb_puts(&b, "), ");
    if (st->nargs == 3)
        ex_as(&b, st->args[2], 'L');
    else
        sb_puts(&b, "0");
    sb_printf(&b, ", %d);", st->nargs == 3);
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

const StmtDef snd_stmts[] = {
    {"BEEP", NULL, "beep", "", NULL, NULL, NULL},
    {"SOUND", NULL, NULL, NULL, parse_sound, sema_sound, emit_sound},
    {"PLAY", NULL, NULL, NULL, parse_play, sema_play, emit_play},
    {"_WAVE", NULL, NULL, NULL, NULL, sema_wave, emit_wave},
    {"_SNDRAW", NULL, NULL, NULL, NULL, sema_sndraw, emit_sndraw},
    {"_SNDRAWDONE", NULL, "sndrawdone", "", NULL, NULL, NULL},
    {0},
};
