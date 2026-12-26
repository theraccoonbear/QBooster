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
    if (st->nargs > 6 && st->args[6])
        fatal_at(st->line, "SOUND with a voice argument is not supported yet");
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

/* PLAY string: qb64pe's further voice strings (PLAY a$, b$, c$, d$) are not supported yet. */
static void sema_play(Sema *s, Stmt *st) {
    if (st->nargs > 1)
        fatal_at(st->line, "PLAY with more than one string is not supported yet");
    if (st->nargs != 1 || !st->args[0])
        fatal_at(st->line, "PLAY needs a string");
    sx_expr(s, st->args[0]);
    sx_need_str(st->args[0], "PLAY");
}

static void emit_play(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, RT("play") "(");
    ex_as(&b, st->args[0], 'S');
    sb_puts(&b, ");");
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

const StmtDef snd_stmts[] = {
    {"BEEP", NULL, "beep", "", NULL, NULL, NULL},
    {"SOUND", NULL, NULL, NULL, parse_sound, sema_sound, emit_sound},
    {"PLAY", NULL, NULL, NULL, NULL, sema_play, emit_play},
    {"_SNDRAW", NULL, NULL, NULL, NULL, sema_sndraw, emit_sndraw},
    {"_SNDRAWDONE", NULL, "sndrawdone", "", NULL, NULL, NULL},
    {0},
};
