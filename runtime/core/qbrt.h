/*
 * qbrt.h - runtime API used by C code that qbooster generates.
 *
 * Numeric semantics follow what qb64pe 4.5.0 generates on Linux x86-64
 * (see docs/adr/0001-*.md and conformance/). Where a helper mirrors a
 * QB64-PE libqb function, its comment names the original.
 */
#ifndef QBRT_H
#define QBRT_H

#include <limits.h>
#include <math.h>
#include <stddef.h>
#include <stdint.h>

/* ---- strings ------------------------------------------------------------ */

struct qbrt_field;

typedef struct qbrt_str {
    char *chr;
    int32_t len;
    int32_t cap;
    uint8_t tmp; /* 1 = statement temporary, freed by qbrt_tmp_free_to() */
    uint8_t dead;  /* 1 = its variable is gone; freed with its last pin. 2 = it holds the memory of an array: qbrt_arr_pin() */
    int32_t pins;  /* the statements that still use it: qbrt_str_pin() */
    struct qbrt_field *field; /* FIELD: the record buffer window this string mirrors, or NULL */
} qbrt_str;

qbrt_str *qbrt_str_new_var(void);                    /* empty, owned by a variable */
void qbrt_str_free(qbrt_str *var);                   /* frees a variable's string */
qbrt_str *qbrt_str_lit(const char *s, int32_t len); /* temporary copy of a literal */
qbrt_str *qbrt_str_tmp_copy(qbrt_str *s);            /* temporary copy (a value argument) */
qbrt_str *qbrt_str_pin(qbrt_str *s);                 /* s, not freed before the mark's temporaries are */
qbrt_str *qbrt_str_ret(qbrt_str *var);               /* turns a FUNCTION's result variable into a temporary */
qbrt_str *qbrt_str_ret_fit(qbrt_str *var, int32_t n); /* the same for a result typed STRING * n: n bytes */
void qbrt_str_nul(qbrt_str *var, int32_t n);          /* var = n NUL bytes */
qbrt_str *qbrt_str_add(qbrt_str *a, qbrt_str *b);    /* temporary a + b */
void qbrt_str_set(qbrt_str *dst, qbrt_str *src);     /* dst = src (copy) */
int32_t qbrt_str_eq(qbrt_str *a, qbrt_str *b);       /* -1 true, 0 false */
int32_t qbrt_str_ne(qbrt_str *a, qbrt_str *b);
int32_t qbrt_str_lt(qbrt_str *a, qbrt_str *b);
int32_t qbrt_str_gt(qbrt_str *a, qbrt_str *b);
int32_t qbrt_str_le(qbrt_str *a, qbrt_str *b);
int32_t qbrt_str_ge(qbrt_str *a, qbrt_str *b);

/* SWAP (qb64pe internal/c/qbx.cpp swap_string, swap_8 ... swap_block) */
void qbrt_swap_str(qbrt_str *a, qbrt_str *b);
static inline void qbrt_swap_mem(void *a, void *b, size_t n) {
    unsigned char *p = (unsigned char *)a, *q = (unsigned char *)b;
    for (size_t i = 0; i < n; i++) {
        unsigned char t = p[i];
        p[i] = q[i];
        q[i] = t;
    }
}

/* Statement temporaries. Each generated function takes a mark on entry and
 * frees the temporaries above it after every statement, so a SUB called in
 * the middle of an expression leaves its caller's temporaries alone. These
 * run after every statement, so the common case (nothing above the mark) is
 * inline. Every STRING * n write-back record (qbrt_fixstr_ref) belongs to a
 * temporary still on the stack, so with none above the mark there is no
 * write-back to do either. */
extern size_t qbrt_tmp_count;        /* temporaries on the stack */
void qbrt_tmp_release(size_t mark); /* write-backs and frees above mark */
static inline size_t qbrt_tmp_mark(void) {
    return qbrt_tmp_count;
}
static inline void qbrt_tmp_free_to(size_t mark) {
    if (qbrt_tmp_count > mark)
        qbrt_tmp_release(mark);
}
void qbrt_tmp_cleanup(void); /* free every temporary */

/* STR$ (mirrors qbs_str() overloads in libqb/src/qbs_str.cpp) */
qbrt_str *qbrt_str_i64(int64_t v);
qbrt_str *qbrt_str_u64(uint64_t v);
qbrt_str *qbrt_str_single(float v);
qbrt_str *qbrt_str_double(double v);
qbrt_str *qbrt_str_float(long double v);

/* _TOSTR$ (libqb/src/qbs__tostr.cpp qbs__tostr overloads) */
qbrt_str *qbrt_tostr_i64(int64_t v, int32_t digits, int32_t passed);
qbrt_str *qbrt_tostr_u64(uint64_t v, int32_t digits, int32_t passed);
qbrt_str *qbrt_tostr_single(float v, int32_t digits, int32_t passed);
qbrt_str *qbrt_tostr_double(double v, int32_t digits, int32_t passed);
qbrt_str *qbrt_tostr_float(long double v, int32_t digits, int32_t passed);

/* String functions (libqb qbs.cpp, string_functions.cpp, qbs_val.cpp,
 * hexoctbin.cpp). Results are temporaries. "passed" is a bit mask of the
 * optional arguments that were given. */
qbrt_str *qbrt_left(qbrt_str *s, int32_t n);
qbrt_str *qbrt_right(qbrt_str *s, int32_t n);
qbrt_str *qbrt_mid(qbrt_str *s, int32_t start, int32_t n, int32_t passed);
void qbrt_mid_set(qbrt_str *dst, int32_t start, int32_t n, qbrt_str *src, int32_t passed);
void qbrt_asc_set(qbrt_str *dst, int32_t pos, int32_t code);
qbrt_str *qbrt_ltrim(qbrt_str *s);
qbrt_str *qbrt_rtrim(qbrt_str *s);
qbrt_str *qbrt_ucase(qbrt_str *s);
qbrt_str *qbrt_lcase(qbrt_str *s);
qbrt_str *qbrt_chr(int32_t code);
int32_t qbrt_asc(qbrt_str *s, int32_t pos, int32_t passed);
int32_t qbrt_instr(int32_t start, qbrt_str *s, qbrt_str *find, int32_t passed);
int32_t qbrt_instrrev(int32_t start, qbrt_str *s, qbrt_str *find, int32_t passed);
qbrt_str *qbrt_space(int32_t n);
qbrt_str *qbrt_string_n(int32_t n, int32_t code);
qbrt_str *qbrt_string_s(int32_t n, qbrt_str *s);
long double qbrt_val(qbrt_str *s);
int64_t qbrt_val_i64(qbrt_str *s);
uint64_t qbrt_val_u64(qbrt_str *s);
qbrt_str *qbrt_hex(int64_t v, int32_t neg_size);
qbrt_str *qbrt_hex_float(long double v);
qbrt_str *qbrt_oct(int64_t v, int32_t neg_bits);
qbrt_str *qbrt_oct_float(long double v);
qbrt_str *qbrt_bin(int64_t v, int32_t neg_bits);
qbrt_str *qbrt_bin_float(long double v);
qbrt_str *qbrt_trim(qbrt_str *s);
int32_t qbrt_strcmp(qbrt_str *a, qbrt_str *b);
int32_t qbrt_stricmp(qbrt_str *a, qbrt_str *b);

/* qbrt_encode.c: Base64, CRC-32, Adler-32, MD5 and URL encoding */
qbrt_str *qbrt_base64encode(qbrt_str *s);
qbrt_str *qbrt_base64decode(qbrt_str *s);
qbrt_str *qbrt_inflate(qbrt_str *z, int64_t size, int32_t passed); /* qbrt_inflate.c */
uint32_t qbrt_crc32(qbrt_str *s);
uint32_t qbrt_adler32(qbrt_str *s);
qbrt_str *qbrt_md5(qbrt_str *s);
qbrt_str *qbrt_encodeurl(qbrt_str *s);
qbrt_str *qbrt_decodeurl(qbrt_str *s);

/* ---- byte order ----------------------------------------------------------- */

/* qb64pe runs little-endian only, so the bytes of a number that a program can
 * see (in a file through GET and PUT, through _MEM) are its little-endian
 * bytes. On a big-endian target (the Wii U, docs/adr/1431-*.md) the runtime
 * and generated code reverse them where they cross. */
#if defined(__BYTE_ORDER__) && defined(__ORDER_BIG_ENDIAN__) && __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__
#define QBRT_BIG_ENDIAN 1
#else
#define QBRT_BIG_ENDIAN 0
#endif
/* Copy n bytes, numbers of w bytes each, between their native and their
 * little-endian bytes (either way: the same reversal); a plain copy when the
 * host is little-endian or w is 0 or 1. n is a multiple of w. */
void qbrt_le_copy(void *dst, const void *src, int64_t n, int32_t w);

/* ---- MKI$/MKL$/MKS$/MKD$ and CVI/CVL/CVS/CVD ---------------------------- */

/* Little-endian byte layout on every host (qb64pe copies the C value's bytes
 * on x86-64; the Microsoft Binary Format forms below are ports of libqb's). The CV
 * functions raise error 5 when the string is shorter than the width and
 * ignore any bytes past it (conformance/cv_short, cv_roundtrip). */
qbrt_str *qbrt_mki(int32_t v); /* the low 16 bits */
qbrt_str *qbrt_mkl(int32_t v);
qbrt_str *qbrt_mks(float v);
qbrt_str *qbrt_mkd(double v);
/* _MK$/_CV with _INTEGER64 (8 bytes) and _FLOAT (32 bytes: the long double's
 * bytes, then zeros; conformance/mk_typed, cv_typed). */
qbrt_str *qbrt_mki64(int64_t v);
qbrt_str *qbrt_mkf(long double v);
int64_t qbrt_cvi64(qbrt_str *s);
long double qbrt_cvf(qbrt_str *s);
int16_t qbrt_cvi(qbrt_str *s);
int32_t qbrt_cvl(qbrt_str *s);
float qbrt_cvs(qbrt_str *s);
double qbrt_cvd(qbrt_str *s);
/* _MK$/_CV with _BYTE, the unsigned types, _OFFSET (8 bytes on every target, ADR-0014) and
 * _BIT (the low bit in one byte; _CV gives -1 or 0, or 1 or 0 unsigned, as a 64-bit integer; a
 * _BIT * n is refused by qb64pe, conformance/errors/mk_bit_size). conformance/mk_typed_more,
 * cv_typed_more. */
qbrt_str *qbrt_mkb(int8_t v);
qbrt_str *qbrt_mkub(uint8_t v);
qbrt_str *qbrt_mkui(uint16_t v);
qbrt_str *qbrt_mkul(uint32_t v);
qbrt_str *qbrt_mkui64(uint64_t v);
qbrt_str *qbrt_mko(int64_t v);
qbrt_str *qbrt_mkuo(uint64_t v);
qbrt_str *qbrt_mkbit(int64_t v);
qbrt_str *qbrt_mkubit(uint64_t v);
int8_t qbrt_cvb(qbrt_str *s);
uint8_t qbrt_cvub(qbrt_str *s);
uint16_t qbrt_cvui(qbrt_str *s);
uint32_t qbrt_cvul(qbrt_str *s);
uint64_t qbrt_cvui64(qbrt_str *s);
int64_t qbrt_cvo(qbrt_str *s);
uint64_t qbrt_cvuo(qbrt_str *s);
int64_t qbrt_cvbit(qbrt_str *s);
uint64_t qbrt_cvubit(qbrt_str *s);
/* MKSMBF$, MKDMBF$, CVSMBF, CVDMBF: Microsoft Binary Format; an overflow or a string that is
 * too short is error 5 (conformance/mbf_single, mbf_double) */
qbrt_str *qbrt_mksmbf(float v);
qbrt_str *qbrt_mkdmbf(double v);
float qbrt_cvsmbf(qbrt_str *s);
double qbrt_cvdmbf(qbrt_str *s);

/* ---- fixed-length strings (STRING * n) ----------------------------------- */

/* A STRING * n variable is n bytes of storage. It starts as n NULs, an
 * assignment copies at most n bytes and pads with spaces, and reading it
 * gives the full n bytes (conformance/fixstr). */
void qbrt_fixstr_init(char *buf, int32_t n);
void qbrt_fixstr_set(char *buf, int32_t n, qbrt_str *src);
qbrt_str *qbrt_fixstr_get(const char *buf, int32_t n); /* temporary copy */
/* An argument for a STRING parameter: a temporary copy that the variable takes
 * back (truncated or padded) when the statement ends. */
qbrt_str *qbrt_fixstr_ref(char *buf, int32_t n);
void qbrt_fixstr_flush(size_t mark); /* qbrt_tmp_free_to(): the write-backs above mark */

/* ---- READ from DATA (libqb: sub_read_string, func_read_float, ...) --------- */

/* The program's DATA is one byte stream (items with their quotes, each ended
 * by a comma); the generated code keeps the read offset. A failed read
 * leaves the offset where it was and raises error 4 (out of data), 2 (not a
 * number) or 6 (overflow); numeric reads then give 0, and nothing is read
 * while an error is pending. bits is the type's width; integer types up to
 * 32 bits and floats go through qbrt_read_float (flags: 1 float, 2 unsigned),
 * the 64-bit integers and _OFFSET through qbrt_read_int64 or qbrt_read_uint64
 * (libqb picks them the same way). */
long double qbrt_read_float(const uint8_t *data, int64_t *off, int64_t size, int32_t bits, int32_t flags);
int64_t qbrt_read_int64(const uint8_t *data, int64_t *off, int64_t size);
uint64_t qbrt_read_uint64(const uint8_t *data, int64_t *off, int64_t size);
void qbrt_read_string(const uint8_t *data, int64_t *off, int64_t size, qbrt_str *dst);
void qbrt_read_fixstr(const uint8_t *data, int64_t *off, int64_t size, char *buf, int32_t n);

/* ---- audio: _SNDRATE, _SNDRAW, _SNDRAWLEN, _SNDRAWDONE ------------------- */

/* The default raw sound queue only (no handle from _SNDOPENRAW). Samples
 * are SINGLE; the mono form duplicates the value into both channels.
 * Headless semantics: docs/adr/0005-headless-audio-queue.md. */
int32_t qbrt_sndrate(void);
void qbrt_sndraw(float left, float right);
void qbrt_sndraw_mono(float v);
double qbrt_sndrawlen(void); /* seconds of audio queued and not yet played */
void qbrt_sndrawdone(void);
void qbrt_snd_mix(unsigned stream, const float *lr, size_t frames); /* frames of SOUND and PLAY voice 0 to 3, summed with the other streams */
void qbrt_snd_attach(unsigned stream);                             /* a voice (0 to 3) is made: the order streams are made in is the order the mixer adds them in */
void qbrt_snd_voices(void);                                        /* at the end of SOUND and PLAY: gives the voices to a device that plays them by itself */
void qbrt_snd_poll(void);                                          /* hands the mixed streams and the raw samples to the backend */
void qbrt_beep(void);                                      /* BEEP */
void qbrt_play(qbrt_str *voice1, qbrt_str *voice2, qbrt_str *voice3, qbrt_str *voice4,
               int32_t passed);                            /* PLAY a$ [, b$ [, c$ [, d$]]]; passed: 1 b$, 2 c$, 4 d$ */
void qbrt_wave(uint32_t voice, const void *data, int64_t bytes, uint32_t frames, int32_t passed); /* _WAVE voice, array() [, frames] */
double qbrt_play_func(uint32_t voice, int32_t passed);     /* PLAY(n): seconds still to play */
void qbrt_sound(float frequency, float ticks, float volume, float pan, int32_t waveform, float param, uint32_t voice,
                int32_t option, int32_t passed);           /* SOUND; passed: 1 f and ticks, 2 volume, 4 pan, 8 waveform, 16 parameter, 32 voice; option 1 WAIT, 2 RESUME */
extern int32_t qbrt_qbasic_sound; /* 1: after MB, SOUND and PLAY wait while the queue is full (qbooster --qbasic-sound) */
void qbrt_snd_finish(void); /* at END and SYSTEM: hands the staged samples to the backend */

/* ---- PRINT -------------------------------------------------------------- */

void qbrt_print(qbrt_str *s);     /* a PRINT item: the text as is, on a new row first when it does not fit */
void qbrt_print_num(qbrt_str *s); /* a formatted number: the text plus one space, as one item */
void qbrt_print_tab(void);        /* the ',' separator */
void qbrt_print_newline(void);
/* qbs_print(s, newline) without the fitting of an item: INPUT's prompt, WRITE, PRINT USING, FILES */
void qbrt_print_raw(qbrt_str *s, int32_t newline);
void qbrt_echo(qbrt_str *s);
void qbrt_controlchr_set(int32_t off);
int32_t qbrt_controlchr(void);
void qbrt_log_message(qbrt_str *s);
int32_t qbrt_logminlevel(void);
void qbrt_console_title(qbrt_str *s);
void qbrt_title(qbrt_str *title);   /* _TITLE (gfx/qbrt_window.c) */
qbrt_str *qbrt_title_get(void);     /* _TITLE$ */
/* File drops and the window's place and handle: libqb has them on Windows only
 * (gfx/qbrt_window.c, docs/adr/1699-*.md). */
void qbrt_acceptfiledrop(int32_t on_off); /* _ACCEPTFILEDROP: 0 no word, 1 ON, 2 OFF */
int32_t qbrt_acceptfiledrop_get(void);
void qbrt_finishdrop(void);
int32_t qbrt_totaldroppedfiles(void);
qbrt_str *qbrt_droppedfile(int32_t index, int32_t passed);
int32_t qbrt_screenx(void);
int32_t qbrt_screeny(void);
uint64_t qbrt_windowhandle(void);
/* _SCREENMOVE x, y (passed 2) or _MIDDLE (passed 1), _SCREENICON (statement and
 * function), _SCREENEXISTS (gfx/qbrt_window.c, docs/adr/1700-*.md) */
void qbrt_screenmove(int32_t x, int32_t y, int32_t passed);
void qbrt_screenicon(void);
int32_t qbrt_screenicon_get(void);
/* The dialogs (core/qbrt_dialog.c, docs/adr/1710-*.md); passed: one bit for each argument */
void qbrt_messagebox(qbrt_str *title, qbrt_str *text, qbrt_str *icon, int32_t passed);
int32_t qbrt_messagebox_get(qbrt_str *title, qbrt_str *text, qbrt_str *type, qbrt_str *icon, int32_t button, int32_t passed);
void qbrt_notifypopup(qbrt_str *title, qbrt_str *text, qbrt_str *icon, int32_t passed);
qbrt_str *qbrt_inputbox(qbrt_str *title, qbrt_str *text, qbrt_str *initial, int32_t passed);
qbrt_str *qbrt_openfiledialog(qbrt_str *title, qbrt_str *path, qbrt_str *patterns, qbrt_str *name, int32_t multiple, int32_t passed);
qbrt_str *qbrt_savefiledialog(qbrt_str *title, qbrt_str *path, qbrt_str *patterns, qbrt_str *name, int32_t passed);
qbrt_str *qbrt_selectfolderdialog(qbrt_str *title, qbrt_str *path, int32_t passed);
uint32_t qbrt_colorchooserdialog(qbrt_str *title, int64_t colour, int32_t passed);
int32_t qbrt_screenexists(void);
void qbrt_icon(int32_t icon, int32_t small, int32_t passed); /* _ICON (gfx/qbrt_icon.c); passed: 1 = icon, 2 = small */
/* _CLIPBOARD$ and _CLIPBOARDIMAGE (gfx/qbrt_clipboard.c, docs/adr/1709-*.md) */
void qbrt_clipboard_set(qbrt_str *text);
qbrt_str *qbrt_clipboard(void);
void qbrt_clipboardimage_set(int32_t handle);
int32_t qbrt_clipboardimage(void);
void qbrt_console_font(qbrt_str *name, int32_t size);
void qbrt_console_cursor(int32_t size, int32_t passed);
int32_t qbrt_consoleinput(void);
int32_t qbrt_cinp(void);
/* TAB(column) and SPC(count) (func_tab, func_spc): on the write page, or between
 * qbrt_file_ctx_begin and qbrt_file_ctx_end (one PRINT # or WRITE # statement)
 * counting from the column of the file */
qbrt_str *qbrt_tab(int32_t column);
qbrt_str *qbrt_spc(int32_t count);
int32_t qbrt_file_ctx_begin(int32_t fileno);   /* PRINT # / WRITE #: TAB and SPC count in the file; returns fileno */
void qbrt_file_ctx_end(void);

/* ---- program control and errors ----------------------------------------- */

void qbrt_program(void);   /* defined by the generated code */
void qbrt_end(int code);   /* END [code] */
/* A wait for a key that can never arrive (qbrt_plat_key_can_arrive): ends the program with
 * msg on stderr and status 1. */
void qbrt_no_key(const char *msg);
void qbrt_system(int code); /* SYSTEM */

/* Host-driven execution (core/qbrt_host.c, docs/adr/1062-*.md). In the
 * default straight-through mode qbrt_yield returns at once. */
enum { QBRT_YIELD_FRAME = 1, QBRT_YIELD_WAIT, QBRT_YIELD_POLL };
void qbrt_yield(int kind);   /* POLL yields only once the poll budget has passed */
void qbrt_wait_ns(uint64_t ns); /* every wait of the runtime: a wait yield, then the platform's sleep */
void qbrt_wait_input(void);  /* before a console line read: wait yields until a line is there */
#if defined(__GNUC__)
__attribute__((noreturn))
#endif
void qbrt_exit(int code);    /* end the program: exit(), or "finished" to the host; does not return */
int qbrt_host_main(int argc, char **argv); /* main() with QBRT_EXEC=host: the desktop host loop */
/* A backend's work that runs on the host's thread (docs/adr/1222-*.md):
 * host-driven, fn(arg) runs there while the program waits; straight
 * through, at once. */
void qbrt_host_call(void (*fn)(void *), void *arg);
/* The back-edge watchdog (qbooster --watchdog): the generated code runs
 * "if (--qbrt_wd_left < 0) qbrt_watchdog();" on every loop back-edge. */
extern int32_t qbrt_wd_left;
void qbrt_watchdog(void);

/* PRINT [#n,] USING (libqb.cpp print_using and its print_using_integer64,
 * _uinteger64, _single, _double, _float callers): begin copies the format,
 * one call per item appends its formatted text, then print or file_print
 * writes it all (only the text so far, with no line end, when an error is
 * pending) and frees the state. */
typedef struct qbrt_using {
    char *fmt, *out;
    int32_t flen, olen, ocap, pos;
} qbrt_using;
void qbrt_using_begin(qbrt_using *u, qbrt_str *fmt);
void qbrt_using_str(qbrt_using *u, qbrt_str *s);
void qbrt_using_i64(qbrt_using *u, int64_t v);
void qbrt_using_u64(qbrt_using *u, uint64_t v);
void qbrt_using_single(qbrt_using *u, float v);
void qbrt_using_double(qbrt_using *u, double v);
void qbrt_using_float(qbrt_using *u, long double v);
void qbrt_using_print(qbrt_using *u, int32_t newline);
void qbrt_using_file_print(qbrt_using *u, int32_t fileno, int32_t newline);

/* Runtime errors work as in qb64pe (libqb error_handle.cpp): a failing call
 * records the error and returns; the generated code calls qbrt_check()
 * after each statement, which runs the ON ERROR handler or ends the
 * program. */
extern int32_t qbrt_new_error;            /* pending error number, 0 if none */
extern int qbrt_err_dispatch;             /* handler the program is entered for */
void qbrt_error(int code);                /* raise an error (ERROR n) */
void qbrt_check(int line, int incl_line, const char *incl_file);
void qbrt_set_error_entry(void (*entry)(void)); /* the module-level code */
void qbrt_on_error_goto(int handler);     /* 0 disables and clears the handler history */
void qbrt_on_error_newhandler(int handler); /* ON ERROR GOTO _NEWHANDLER */
void qbrt_on_error_lasthandler(void);     /* ON ERROR GOTO _LASTHANDLER */
int qbrt_resume(void);                    /* RESUME NEXT / label: 1 if an error was being handled */
int qbrt_resume_retry(void);              /* RESUME (retry): qbrt_resume() that also sets qbrt_retry */
extern int qbrt_retry;                    /* the handler ended with RESUME (retry) */
/* After a check that may have run the handler: whether to run the statement
 * again (libqb's error_retry, which evnt() turns into r). */
static inline int qbrt_retried(void) {
    if (!qbrt_retry)
        return 0;
    qbrt_retry = 0;
    return 1;
}
uint32_t qbrt_err(void);                  /* ERR */
extern double qbrt_last_line;             /* the last line number passed (set at each numbered line) */
double qbrt_erl(void);                    /* ERL: qbrt_last_line when the handled error was raised */
int32_t qbrt_errorline(void);            /* _ERRORLINE */
int32_t qbrt_inclerrorline(void);         /* _INCLERRORLINE */
qbrt_str *qbrt_inclerrorfile(void);       /* _INCLERRORFILE$ */
qbrt_str *qbrt_errormessage(int32_t code, int32_t passed);
extern int32_t qbrt_asserts;              /* $ASSERTS: _ASSERT checks its condition */
void qbrt_assert(int32_t cond, qbrt_str *msg, int32_t passed); /* _ASSERT; passed: 1 = message */
void qbrt_unimplemented(const char *what); /* a form not implemented yet: reports and exits 1 */
/* A condition (IF, DO, CASE): frees the temporaries above mark and handles
 * a pending error; returns v (the generated code passes "expr != 0"), or 1
 * when an error was handled, which enters the block as qb64pe's
 * "cond || is_error_pending()" does. */
static inline int qbrt_cond(size_t mark, int v, int line, int incl_line, const char *incl_file) {
    qbrt_tmp_free_to(mark);
    if (qbrt_new_error) {
        qbrt_check(line, incl_line, incl_file);
        return 1;
    }
    return v;
}
/* An ELSEIF condition: frees the temporaries and leaves a pending error to
 * the next statement, as qb64pe does. */
static inline int qbrt_cond_free(size_t mark, int v) {
    qbrt_tmp_free_to(mark);
    return v;
}
/* qbrt_cond for a condition that leaves no temporaries (the emitter decides;
 * a condition that can raise no error either is a plain C test). */
static inline int qbrt_cond_err(int v, int line, int incl_line, const char *incl_file) {
    if (qbrt_new_error) {
        qbrt_check(line, incl_line, incl_file);
        return 1;
    }
    return v;
}
/* qbrt_cond and qbrt_cond_err in a function that keeps array element
 * addresses: the handler can change any array or variable, so *kept (the
 * bits saying which addresses are current) is cleared before it runs
 * (docs/adr/1220-kept-element-addresses.md). */
static inline int qbrt_cond_kept(size_t mark, int v, uint64_t *kept, int line, int incl_line, const char *incl_file) {
    qbrt_tmp_free_to(mark);
    if (qbrt_new_error) {
        *kept = 0;
        qbrt_check(line, incl_line, incl_file);
        return 1;
    }
    return v;
}
static inline int qbrt_cond_err_kept(int v, uint64_t *kept, int line, int incl_line, const char *incl_file) {
    if (qbrt_new_error) {
        *kept = 0;
        qbrt_check(line, incl_line, incl_file);
        return 1;
    }
    return v;
}

/* GOSUB/RETURN: one stack of return point numbers for the whole program, as
 * libqb keeps it (return_point[]). The generated code of each function maps
 * a popped number to its own labels; a number it does not know is error 3. */
void qbrt_gosub_push(uint32_t point);
int qbrt_gosub_pop(uint32_t *point); /* 0 when the stack is empty */

/* ---- numeric functions --------------------------------------------------- */

float qbrt_rnd(float n, int32_t passed);          /* func_rnd */
void qbrt_randomize(double seed, int32_t passed);  /* sub_randomize; passed 3 = USING */
double qbrt_timer(double accuracy, int32_t passed); /* func_timer */
qbrt_str *qbrt_date(void);                         /* DATE$: MM-DD-YYYY */
qbrt_str *qbrt_time(void);                         /* TIME$: HH:MM:SS */
void qbrt_date_set(qbrt_str *s);                    /* DATE$ = s: sub_date, a stub in libqb */
void qbrt_time_set(qbrt_str *s);                    /* TIME$ = s: sub_time, a stub in libqb */
void qbrt_delay(double seconds);                    /* sub__delay: error 5 below 0 or above 2147483.647 */
void qbrt_limit(double fps);                        /* sub__limit: error 5 at or below 0 or under 1/60 per second */
void qbrt_sleep(int32_t seconds, int32_t passed);   /* sub_sleep: 0 or less waits with no limit */

/* ---- input devices and keys (qbrt_input.c) ----------------------------------- */

/* passed: 1 = the argument was given */
int32_t qbrt_devices(void);
qbrt_str *qbrt_device(int32_t d, int32_t passed);
int32_t qbrt_deviceinput(int32_t d, int32_t passed);
int32_t qbrt_lastbutton(int32_t d, int32_t passed);
int32_t qbrt_lastaxis(int32_t d, int32_t passed);
int32_t qbrt_lastwheel(int32_t d, int32_t passed);
int32_t qbrt_button(int32_t n, int32_t passed);
int32_t qbrt_buttonchange(int32_t n, int32_t passed);
float qbrt_axis(int32_t n, int32_t passed);
float qbrt_wheel(int32_t n, int32_t passed);
/* Input events for the device queues, as libqb's input handlers add them
 * (dev: 1 keyboard, 2 mouse, 3 and up controllers; index from 0). Out of
 * range devices or indexes are ignored. button_state is the newest queued
 * value, which libqb's reportKeyState compares before adding a key event. */
void qbrt_device_event_button(int32_t dev, int32_t index, int down);
void qbrt_device_event_axis(int32_t dev, int32_t index, float value);
void qbrt_device_event_wheel(int32_t dev, int32_t index, float value);
/* Axes 1 and 2 in one event, as GLUT_MOTION_FUNC sets them. */
void qbrt_device_event_xy(int32_t dev, float x, float y);
int qbrt_device_button_state(int32_t dev, int32_t index);
int32_t qbrt_keydown(int32_t code);
int32_t qbrt_keyhit(void);
qbrt_str *qbrt_inkey(void);                        /* INKEY$ */
void qbrt_keyclear(int32_t buf, int32_t passed);   /* _KEYCLEAR: error 5 outside 1 to 3 */
/* Fetches the platform's pending input events into the keyboard and mouse
 * state (qbrt_keys.c); every input function calls it. */
void qbrt_input_pump(void);
/* libqb's sleep_break: cleared when SLEEP starts, set by a key press; reading
 * it fetches the pending input events first. */
void qbrt_sleep_break_clear(void);
int qbrt_sleep_break(void);

/* ---- the mouse (qbrt_mouse.c) ----------------------------------------------- */

int32_t qbrt_mouseinput(void);                     /* _MOUSEINPUT: -1 when a message was taken */
int32_t qbrt_mousebutton(int32_t i);               /* _MOUSEBUTTON: error 5 below 1 */
int32_t qbrt_mousewheel(void);                     /* _MOUSEWHEEL */
/* The current message's pointer position in window pixels. */
void qbrt_mouse_pos(int32_t *x, int32_t *y);
/* Input events, as freeglut's callbacks give them to libqb (button: the
 * X11 number). */
void qbrt_mouse_move(int32_t x, int32_t y);
void qbrt_mouse_button(int32_t button, int down, int32_t x, int32_t y);

/* Alt+Enter: the next full-screen mode, as libqb's keydown steps it
 * (qbrt_window.c). */
void qbrt_fullscreen_alt_enter(void);
/* The display page's size in pixels as the window last showed it, 0 by 0
 * before it has shown one (libqb's x_monitor, y_monitor; qbrt_window.c). */
void qbrt_screen_shown_size(int32_t *w, int32_t *h);
/* The window has this size, not by the program's doing; insisted: and it is to stay
 * (QBRT_EV_RESIZE; qbrt_window.c). */
void qbrt_window_resized(int32_t w, int32_t h, int insisted);

/* ---- files, environment --------------------------------------------------- */

/* OPEN modes as libqb numbers them: 1 RANDOM, 2 BINARY, 3 INPUT, 4 OUTPUT,
 * 5 APPEND; access 0 none, 1 ACCESS READ WRITE, 2 ACCESS READ, 3 ACCESS WRITE;
 * reclen is LEN =, used when passed is 1 */
void qbrt_open(qbrt_str *name, int32_t mode, int32_t access, int32_t fileno, int64_t reclen, int32_t passed);
void qbrt_open_gw(qbrt_str *modestr, int32_t fileno, qbrt_str *name, int64_t reclen, int32_t passed);
void qbrt_close(int32_t fileno, int32_t passed);  /* passed 0: close every file */
void qbrt_file_print(int32_t fileno, qbrt_str *s, int32_t extraspace, int32_t tab, int32_t newline);
/* The column PRINT # has reached in an open file, or 0 if fileno names none */
int32_t qbrt_file_column(int32_t fileno);
void qbrt_file_line_input(int32_t fileno, qbrt_str *dst);
/* GET #n, [pos], var and PUT #n, [pos], var (pos is used when passed is 1):
 * a variable-length STRING through qbrt_get_str/qbrt_put_str, anything else
 * as len bytes. qbrt_get_bytes returns 1 when it stored into data. */
void qbrt_put_str(int32_t fileno, int64_t pos, qbrt_str *s, int32_t passed);
void qbrt_get_str(int32_t fileno, int64_t pos, qbrt_str *dst, int32_t passed);
void qbrt_put_bytes(int32_t fileno, int64_t pos, const void *data, int64_t len, int32_t passed);
int32_t qbrt_get_bytes(int32_t fileno, int64_t pos, void *data, int64_t len, int32_t passed);
void qbrt_seek(int32_t fileno, int64_t pos);  /* SEEK #n, pos */
int64_t qbrt_seek_pos(int32_t fileno);        /* SEEK(n) */
int64_t qbrt_loc(int32_t fileno);
/* WRITE [#n,] item: is_str quotes the item, else it is a number as STR$ gave it; last ends the line */
void qbrt_file_write(int32_t fileno, qbrt_str *item, int32_t is_str, int32_t last);
void qbrt_write(qbrt_str *item, int32_t is_str, int32_t last);
/* INPUT #n, targets: one call per target; a failed numeric read gives 0 and the rest are skipped */
long double qbrt_file_input_float(int32_t fileno, int32_t bits, int32_t flags); /* flags: 1 float, 2 unsigned */
int64_t qbrt_file_input_int64(int32_t fileno);
uint64_t qbrt_file_input_uint64(int32_t fileno);
void qbrt_file_input_string(int32_t fileno, qbrt_str *dst);
/* INPUT and LINE INPUT from the console (qbrt_cinput.c, ADR-1290): one target per variable.
 * A string target has its variable (STRING * n: its write-back, with fixlen n) in str; a
 * number is returned in i (integers, any width) or f (SINGLE, DOUBLE, _FLOAT); the caller stores it. */
#define QBRT_IN_STRING 1
#define QBRT_IN_FLOAT 2
#define QBRT_IN_UNSIGNED 4
typedef struct {
    int32_t flags, bits, fixlen, set; /* set: the keys reached the number's field */
    qbrt_str *str;
    int64_t i;
    long double f;
} qbrt_input_target;
void qbrt_console_input(qbrt_input_target *t, int32_t n, int32_t newline, int32_t lineinput);
qbrt_str *qbrt_input_file(int32_t n, int32_t fileno); /* INPUT$(n, [#]fileno) */
qbrt_str *qbrt_input_keys(int32_t n);                 /* INPUT$(n), from the keyboard */
int32_t qbrt_eof(int32_t fileno);
int64_t qbrt_lof(int32_t fileno);
void qbrt_lock(int32_t fileno, int64_t start, int64_t end, int32_t passed);
void qbrt_unlock(int32_t fileno, int64_t start, int64_t end, int32_t passed);

/* FIELD, LSET, RSET (libqb file-fields.cpp, sub_lset, sub_rset; conformance/field_*, lset_rset) */
void qbrt_field_new(int32_t fileno);                              /* FIELD #n: starts the list */
void qbrt_field_add(qbrt_str *s, int64_t size);                  /* one `size AS s` */
void qbrt_field_free(qbrt_str *s);                               /* s goes away or is dropped */
void qbrt_field_get(int32_t fileno, int64_t record, int32_t passed); /* GET #n[, record] */
void qbrt_field_put(int32_t fileno, int64_t record, int32_t passed); /* PUT #n[, record] */
void qbrt_lset(qbrt_str *dst, qbrt_str *src);
void qbrt_rset(qbrt_str *dst, qbrt_str *src);
void qbrt_lset_fix(char *buf, int32_t n, qbrt_str *src);       /* STRING * n target */
void qbrt_rset_fix(char *buf, int32_t n, qbrt_str *src);
int32_t qbrt_freefile(void);
void qbrt_kill(qbrt_str *spec);
void qbrt_name(qbrt_str *oldname, qbrt_str *newname);
void qbrt_mkdir(qbrt_str *path);
void qbrt_rmdir(qbrt_str *path);
void qbrt_chdir(qbrt_str *path);
qbrt_str *qbrt_cwd(void);
void qbrt_writefile(qbrt_str *path, qbrt_str *contents);
int32_t qbrt_fileexists(qbrt_str *path);
int32_t qbrt_direxists(qbrt_str *path);
qbrt_str *qbrt_readfile(qbrt_str *path);
int32_t qbrt_openclient(qbrt_str *spec);
qbrt_str *qbrt_files(qbrt_str *spec, int32_t passed);
void qbrt_files_list(qbrt_str *spec, int32_t passed);
void qbrt_reset(void);
qbrt_str *qbrt_fullpath(qbrt_str *spec);
qbrt_str *qbrt_known_dir(qbrt_str *context);
qbrt_str *qbrt_startdir(void);
void qbrt_enter_exe_dir(void);
qbrt_str *qbrt_command(int32_t index, int32_t passed);
int32_t qbrt_commandcount(void);
qbrt_str *qbrt_environ(qbrt_str *name);
void qbrt_environ_set(qbrt_str *s);
qbrt_str *qbrt_os(void);
void qbrt_shell(qbrt_str *cmd, int32_t passed);        /* SHELL [cmd$] */
void qbrt_shell_hidden(qbrt_str *cmd, int32_t passed); /* SHELL _HIDE [cmd$] */
void qbrt_shell_dontwait(qbrt_str *cmd, int32_t passed);        /* SHELL _DONTWAIT cmd$ */
void qbrt_shell_dontwait_hidden(qbrt_str *cmd, int32_t passed); /* SHELL _HIDE _DONTWAIT cmd$ */
int64_t qbrt_shell_func(qbrt_str *cmd);                /* SHELL(cmd$): the exit status */
int64_t qbrt_shellhide_func(qbrt_str *cmd);            /* _SHELLHIDE(cmd$): the wait status */

/* ---- numeric helpers ----------------------------------------------------- */

/* Identity functions. The generated code wraps an operand in one where the C
 * compiler would otherwise diagnose a constant or self-referencing expression
 * that the BASIC program legitimately wrote (-Woverflow, -Wtype-limits,
 * -Wtautological-compare: conformance/cwarn_const.bas). The value and the
 * type of the operand are unchanged, except that qbrt_opq_ll widens.
 * qbrt_opq_int, _uint and _ull below also serve integer comparisons. */
static inline long long qbrt_opq_ll(long long v) { return v; }
static inline float qbrt_opq_float(float v) { return v; }
static inline double qbrt_opq_double(double v) { return v; }
static inline long double qbrt_opq_ldouble(long double v) { return v; }

/* Round to nearest, ties to even, as the x87 FISTP in libqb/include/rounding.h
 * does under the default control word. */
static inline int64_t qbrt_qbr(long double f) {
    int big = 0;
    if (f > 9223372036854775807.0L) {
        big = 1;
        f = f - 9223372036854775808.0L;
    }
    int64_t i;
    if (isnan(f) || f >= 9223372036854775808.0L || f < -9223372036854775808.0L)
        i = INT64_MIN; /* x87 "integer indefinite" */
    else
        i = (int64_t)llrintl(f);
    if (big)
        return (int64_t)((uint64_t)i | 0x8000000000000000u);
    return i;
}

static inline int32_t qbrt_qbr_float_to_long(float f) {
    if (isnan(f) || f >= 2147483648.0f || f < -2147483648.0f)
        return INT32_MIN;
    long long r = llrintf(f);
    if (r > INT32_MAX || r < INT32_MIN)
        return INT32_MIN;
    return (int32_t)r;
}

static inline int32_t qbrt_qbr_double_to_long(double f) {
    if (isnan(f) || f >= 2147483648.0 || f < -2147483648.0)
        return INT32_MIN;
    long long r = llrint(f);
    if (r > INT32_MAX || r < INT32_MIN)
        return INT32_MIN;
    return (int32_t)r;
}

/* x ^ y (pow2 in libqb/include/qbmath.h) */
static inline long double qbrt_pow2(long double x, long double y) {
    if (x < 0 && y != floorl(y)) {
        qbrt_error(5);
        return 0;
    }
    return powl(x, y);
}

/* CINT / CLNG (func_cint_double, func_clng_double, func_cint_int64, ...) */
static inline int32_t qbrt_cint_double(double v) {
    if (v < 32767.5 && v >= -32768.5)
        return qbrt_qbr_double_to_long(v);
    qbrt_error(6);
    return 0;
}
static inline int16_t qbrt_cint_i64(int64_t v) {
    if (v >= -32768 && v <= 32767)
        return (int16_t)v;
    qbrt_error(6);
    return 0;
}
static inline int32_t qbrt_clng_double(double v) {
    if (v < 2147483647.5 && v >= -2147483648.5)
        return qbrt_qbr_double_to_long(v);
    qbrt_error(6);
    return 0;
}
static inline int32_t qbrt_clng_i64(int64_t v) {
    if (v >= INT32_MIN && v <= INT32_MAX)
        return (int32_t)v;
    qbrt_error(6);
    return 0;
}
/* func_cint_uint64, func_clng_uint64 */
static inline int16_t qbrt_cint_u64(uint64_t v) {
    if (v <= 32767)
        return (int16_t)v;
    qbrt_error(6);
    return 0;
}
static inline int32_t qbrt_clng_u64(uint64_t v) {
    if (v <= 2147483647)
        return (int32_t)v;
    qbrt_error(6);
    return 0;
}

/* CSNG / CDBL of a wider float (func_csng_double, func_csng_float,
 * func_cdbl_float: a range check, the value returned as a double) */
static inline double qbrt_csng_double(double v) {
    if (v <= 3.402823466E38 && v >= -3.402823466E38)
        return v;
    qbrt_error(6);
    return 0;
}
static inline double qbrt_csng_float(long double v) {
    if (v <= 3.402823466E38L && v >= -3.402823466E38L)
        return (double)v;
    qbrt_error(6);
    return 0;
}
static inline double qbrt_cdbl_float(long double v) {
    if (v <= 1.7976931348623157E308L && v >= -1.7976931348623157E308L)
        return (double)v;
    qbrt_error(6);
    return 0;
}

/* _SHL / _SHR (func__shl, func__shr in libqb bitops.h: a 64-bit shift by
 * an int). The count is masked to 6 bits, which is what the x86-64 shift
 * instructions do with the count qb64pe's C++ leaves unchecked: _SHL(1, 64)
 * is 1 (conformance/int_shifts.bas). */
static inline uint64_t qbrt_shl(uint64_t v, int32_t n) { return v << (n & 63); }
static inline uint64_t qbrt_shr(uint64_t v, int32_t n) { return v >> (n & 63); }

/* _SETBIT, _RESETBIT, _TOGGLEBIT, _READBIT (func__setbit & co. in bitops.h: 1ull shifted by
 * the bit number, masked to 6 bits as for _SHL; conformance/bit_funcs_wide.bas) */
static inline uint64_t qbrt_setbit(uint64_t v, int32_t n) { return v | 1ull << (n & 63); }
static inline uint64_t qbrt_resetbit(uint64_t v, int32_t n) { return v & ~(1ull << (n & 63)); }
static inline uint64_t qbrt_togglebit(uint64_t v, int32_t n) { return v ^ 1ull << (n & 63); }
static inline int64_t qbrt_readbit(uint64_t v, int32_t n) { return (v & 1ull << (n & 63)) ? -1 : 0; }

/* _ROL, _ROR (func__rol<T>, func__ror<T> in bitops.h: T the unsigned type of the value's
 * width, the count modulo the width) */
#define QBRT_ROTATE(bits, T)                                                                \
    static inline T qbrt_rol##bits(T v, unsigned int c) {                                   \
        c &= bits - 1;                                                                      \
        return (T)((v << c) | (v >> (-c & (bits - 1))));                                    \
    }                                                                                       \
    static inline T qbrt_ror##bits(T v, unsigned int c) {                                   \
        c &= bits - 1;                                                                      \
        return (T)((v >> c) | (v << (-c & (bits - 1))));                                    \
    }
QBRT_ROTATE(8, uint8_t)
QBRT_ROTATE(16, uint16_t)
QBRT_ROTATE(32, uint32_t)
QBRT_ROTATE(64, uint64_t)
#undef QBRT_ROTATE

/* _MIN, _MAX (std::min<T>, std::max<T>) and _CLAMP (func_clamp<T> in extended_math.h: the
 * limits in either order), T the promoted type of the arguments; one set per QB type, named
 * by its qt_code letter (compiler/src/types.c) */
#define QBRT_MINMAX(code, T)                                                                \
    static inline T qbrt_min_##code(T a, T b) { return b < a ? b : a; }                    \
    static inline T qbrt_max_##code(T a, T b) { return a < b ? b : a; }                    \
    static inline T qbrt_clamp_##code(T v, T l1, T l2) {                                    \
        return l1 > l2 ? (v < l2 ? l2 : (v > l1 ? l1 : v)) : (v < l1 ? l1 : (v > l2 ? l2 : v)); \
    }
QBRT_MINMAX(B, int8_t)
QBRT_MINMAX(C, uint8_t)
QBRT_MINMAX(I, int16_t)
QBRT_MINMAX(J, uint16_t)
QBRT_MINMAX(L, int32_t)
QBRT_MINMAX(M, uint32_t)
QBRT_MINMAX(Q, int64_t)
QBRT_MINMAX(U, uint64_t)
QBRT_MINMAX(S, float)
QBRT_MINMAX(D, double)
QBRT_MINMAX(F, long double)
QBRT_MINMAX(O, int64_t)
QBRT_MINMAX(P, uint64_t)
#undef QBRT_MINMAX

/* _CAST of a float to an integer type. qb64pe emits a C cast, which x86-64 compiles to a
 * truncating CVTTSS2SI/CVTTSD2SI of 32 or 64 bits (SINGLE, DOUBLE) or an x87 FISTP of 16, 32
 * or 64 bits under truncation (_FLOAT); a value out of that width's range, or NaN, gives the
 * width's minimum (the "integer indefinite"), and narrower types keep its low bits. An
 * unsigned 64-bit result takes the value less 2^63 from 2^63 up. conformance/cast_range.bas */
static inline int32_t qbrt_cvtt32(double v) {
    return v > -2147483649.0 && v < 2147483648.0 ? (int32_t)v : INT32_MIN;
}
static inline int64_t qbrt_cvtt64(double v) {
    return v >= -9223372036854775808.0 && v < 9223372036854775808.0 ? (int64_t)v : INT64_MIN;
}
static inline uint64_t qbrt_cvttu64(double v) {
    if (v < 9223372036854775808.0)
        return (uint64_t)qbrt_cvtt64(v);
    return (uint64_t)qbrt_cvtt64(v - 9223372036854775808.0) ^ 0x8000000000000000u;
}
static inline int16_t qbrt_fistt16(long double v) {
    return v > -32769.0L && v < 32768.0L ? (int16_t)v : INT16_MIN;
}
static inline int32_t qbrt_fistt32(long double v) {
    return v > -2147483649.0L && v < 2147483648.0L ? (int32_t)v : INT32_MIN;
}
static inline int64_t qbrt_fistt64(long double v) {
    return v >= -9223372036854775808.0L && v < 9223372036854775808.0L ? (int64_t)v : INT64_MIN;
}
static inline uint64_t qbrt_fisttu64(long double v) {
    if (v < 9223372036854775808.0L)
        return (uint64_t)qbrt_fistt64(v);
    return (uint64_t)qbrt_fistt64(v - 9223372036854775808.0L) ^ 0x8000000000000000u;
}

/* _CAST of a float constant expression: g++ folds the cast at compile time, truncating and
 * saturating to the type's range, NaN to 0 (qb64pe in the reference container, ADR-1331;
 * conformance/cast_literal.bas) */
#define QBRT_SATF(code, T, lo, hi)                                    \
    static inline T qbrt_satf_##code(long double v) {                 \
        if (v != v)                                                   \
            return 0;                                                 \
        if (v <= (long double)(lo))                                   \
            return (lo);                                              \
        if (v >= (long double)(hi))                                   \
            return (hi);                                              \
        return (T)v;                                                  \
    }
QBRT_SATF(B, int8_t, INT8_MIN, INT8_MAX)
QBRT_SATF(C, uint8_t, 0, UINT8_MAX)
QBRT_SATF(I, int16_t, INT16_MIN, INT16_MAX)
QBRT_SATF(J, uint16_t, 0, UINT16_MAX)
QBRT_SATF(L, int32_t, INT32_MIN, INT32_MAX)
QBRT_SATF(M, uint32_t, 0, UINT32_MAX)
QBRT_SATF(Q, int64_t, INT64_MIN, INT64_MAX)
QBRT_SATF(U, uint64_t, 0, UINT64_MAX)
QBRT_SATF(O, int64_t, INT64_MIN, INT64_MAX)
QBRT_SATF(P, uint64_t, 0, UINT64_MAX)
#undef QBRT_SATF

/* FIX (func_fix_double: truncation toward zero, in the operand's C type) */
static inline float qbrt_fixf(float v) { return v < 0 ? ceilf(v) : floorf(v); }
static inline double qbrt_fix(double v) { return v < 0 ? ceil(v) : floor(v); }
static inline long double qbrt_fixl(long double v) { return v < 0 ? ceill(v) : floorl(v); }

/* SQR (func_sqr in libqb/include/qbmath.h: computed in double) */
static inline double qbrt_sqr(double v) {
    if (v < 0) {
        qbrt_error(5);
        return 0;
    }
    return sqrt(v);
}

/* LOG (func_log: zero and negative values are error 5) */
static inline double qbrt_log(double v) {
    if (v <= 0) {
        qbrt_error(5);
        return 0;
    }
    return log(v);
}

/* EXP (func_exp_single, func_exp_float: above the limit is error 6) */
static inline double qbrt_exp_single(double v) {
    if (v <= 88.02969)
        return exp(v);
    qbrt_error(6);
    return 0;
}
static inline long double qbrt_exp_float(long double v) {
    if (v <= 709.782712893)
        return expl(v);
    qbrt_error(6);
    return 0;
}

/* ABS (func_abs: the argument's own type; INTEGER wraps, ABS(-32768) = -32768) */
static inline int8_t qbrt_abs_i8(int8_t v) { return (int8_t)(v < 0 ? -v : v); }
static inline int16_t qbrt_abs_i16(int16_t v) { return (int16_t)(v < 0 ? -v : v); }
static inline int32_t qbrt_abs_i32(int32_t v) { return v < 0 ? (int32_t)(0u - (uint32_t)v) : v; }
static inline int64_t qbrt_abs_i64(int64_t v) { return v < 0 ? (int64_t)(0u - (uint64_t)v) : v; }

/* SGN (func_sgn) */
static inline int32_t qbrt_sgn_i64(int64_t v) { return (v > 0) - (v < 0); }
static inline int32_t qbrt_sgn_u64(uint64_t v) { return v != 0; }
static inline int32_t qbrt_sgn_f(float v) { return (v > 0) - (v < 0); }
static inline int32_t qbrt_sgn_d(double v) { return (v > 0) - (v < 0); }
static inline int32_t qbrt_sgn_ld(long double v) { return (v > 0) - (v < 0); }

/* Identity functions for an integer comparison: the operand converted to
 * the comparison's common type, as C would convert it, without the
 * -Wsign-compare / -Wtype-limits diagnostics of the direct form. */
static inline int qbrt_opq_int(int v) { return v; }
static inline unsigned int qbrt_opq_uint(unsigned int v) { return v; }
static inline unsigned long long qbrt_opq_ull(unsigned long long v) { return v; }

/* Integer \ and MOD. In qb64pe they are C++ / and %, and the SIGFPE of x86's
 * divide instruction, on a zero divisor or the most negative value by -1,
 * becomes the critical error 11 (qbx.cpp division_by_zero_handler;
 * conformance/idiv_zero_*, mod_zero_*, idiv_ovf_*, mod_ovf_*). The check
 * makes that the same on every target; on the common path it is one
 * comparison of the divisor. A constant divisor other than 0 and -1 is
 * plain C, and a constant -1 the negation and 0 that g++ folds it to
 * (conformance/int_div_minus1; sema.c div_form). */
#if defined(__GNUC__)
__attribute__((noreturn, cold))
#endif
void qbrt_div_zero(void);
static inline int qbrt_idiv_i(int a, int b) {
    if ((unsigned)b + 1u <= 1u && (b == 0 || a == INT_MIN))
        qbrt_div_zero();
    return a / b;
}
static inline int qbrt_mod_i(int a, int b) {
    if ((unsigned)b + 1u <= 1u && (b == 0 || a == INT_MIN))
        qbrt_div_zero();
    return a % b;
}
static inline long long qbrt_idiv_ll(long long a, long long b) {
    if ((unsigned long long)b + 1u <= 1u && (b == 0 || a == LLONG_MIN))
        qbrt_div_zero();
    return a / b;
}
static inline long long qbrt_mod_ll(long long a, long long b) {
    if ((unsigned long long)b + 1u <= 1u && (b == 0 || a == LLONG_MIN))
        qbrt_div_zero();
    return a % b;
}
static inline unsigned int qbrt_idiv_u(unsigned int a, unsigned int b) {
    if (!b)
        qbrt_div_zero();
    return a / b;
}
static inline unsigned int qbrt_mod_u(unsigned int a, unsigned int b) {
    if (!b)
        qbrt_div_zero();
    return a % b;
}
static inline unsigned long long qbrt_idiv_ull(unsigned long long a, unsigned long long b) {
    if (!b)
        qbrt_div_zero();
    return a / b;
}
static inline unsigned long long qbrt_mod_ull(unsigned long long a, unsigned long long b) {
    if (!b)
        qbrt_div_zero();
    return a % b;
}
static inline int qbrt_idivm1_i(int a) { return -a; }
static inline long long qbrt_idivm1_ll(long long a) { return -a; }
static inline int qbrt_modm1_i(int a) { (void)a; return 0; }
static inline long long qbrt_modm1_ll(long long a) { (void)a; return 0; }

/* _D2R .. _COT (libqb/include/extended_math.h; the error 5 checks and _COTH's body are as qb64pe has them) */
static inline double qbrt_deg2rad(double v) { return v * 0.01745329251994329576923690768489; }
static inline double qbrt_rad2deg(double v) { return v * 57.29577951308232; }
static inline double qbrt_deg2grad(double v) { return v * 1.111111111111111; }
static inline double qbrt_grad2deg(double v) { return v * 0.9; }
static inline double qbrt_rad2grad(double v) { return v * 63.66197723675816; }
static inline double qbrt_grad2rad(double v) { return v * 0.01570796326794896; }
static inline double qbrt_arcsec(double v) {
    if (fabs(v) < 1.0) {
        qbrt_error(5);
        return 0.0;
    }
    return acos(1.0 / v);
}
static inline double qbrt_arccsc(double v) {
    if (fabs(v) < 1.0) {
        qbrt_error(5);
        return 0.0;
    }
    return asin(1.0 / v);
}
static inline double qbrt_arccot(double v) { return 2 * atan(1) - atan(v); }
static inline double qbrt_sech(double v) {
    if (v > 88.02969 || exp(v) + exp(-v) == 0) {
        qbrt_error(5);
        return 0;
    }
    return 2 / (exp(v) + exp(-v));
}
static inline double qbrt_csch(double v) {
    if (v > 88.02969 || exp(v) - exp(-v) == 0) {
        qbrt_error(5);
        return 0;
    }
    return 2 / (exp(v) - exp(-v));
}
static inline double qbrt_coth(double v) {
    if (v > 44.014845 || 2 * exp(v) - 1 == 0) {
        qbrt_error(5);
        return 0;
    }
    return 2 * exp(v) - 1;
}
static inline double qbrt_sec(double v) {
    if (cos(v) == 0) {
        qbrt_error(5);
        return 0;
    }
    return 1 / cos(v);
}
static inline double qbrt_csc(double v) {
    if (sin(v) == 0) {
        qbrt_error(5);
        return 0;
    }
    return 1 / sin(v);
}
static inline double qbrt_cot(double v) {
    if (tan(v) == 0) {
        qbrt_error(5);
        return 0;
    }
    return 1 / tan(v);
}

/* _PI (func_pi in libqb/include/extended_math.h) */
static inline double qbrt_pi(double mult, int32_t passed) {
    if (passed)
        return 3.14159265358979323846264338327950288419716939937510582 * mult;
    return 3.14159265358979323846264338327950288419716939937510582;
}

/* ---- arrays ---------------------------------------------------------------- */

/* An array descriptor (docs/adr/0011-arrays.md). Dimension d is the d-th
 * subscript as written; the first subscript varies fastest, as in qb64pe.
 * Elements are zeroed on allocation; a STRING array holds one qbrt_str * per
 * element. An array that is not allocated (dynamic, before REDIM or after
 * ERASE) has every count 0 and data pointing at a zeroed dummy element, so
 * a failed subscript check reads zero, as qb64pe's nothingvalue does. */
#define QBRT_ARR_MAXDIMS 8
#define QBRT_ARR_ALLOC 1  /* allocated */
#define QBRT_ARR_STATIC 2 /* static: constant bounds, allocated once; ERASE zeroes it */
#define QBRT_ARR_STR 4    /* elements are qbrt_str * */

/* How the generated code sets up, frees, copies and clears one value of a TYPE
 * (its STRING elements are qbrt_str *); copy and clear are NULL for a TYPE
 * without strings, which is copied and zeroed as plain memory. clear keeps the
 * strings themselves and empties them: a caller can hold one. dummy is the zero element of every
 * unallocated array of the TYPE, made on first use
 * (docs/adr/0017-types-and-static.md). */
typedef struct qbrt_udt_ops {
    void (*init)(void *value);
    void (*free)(void *value);
    void (*copy)(void *dst, const void *src);
    void (*clear)(void *value);
    void *dummy;
} qbrt_udt_ops;

typedef struct qbrt_array {
    void *data;
    int64_t lb[QBRT_ARR_MAXDIMS];
    int64_t n[QBRT_ARR_MAXDIMS];
    int64_t st[QBRT_ARR_MAXDIMS];
    int32_t ndims;
    int32_t elsize;
    int32_t flags;
    qbrt_udt_ops *ops; /* an array of a TYPE; NULL otherwise */
    struct qbrt_mem_lock *lock; /* _MEM(array): made on first use, renewed by DIM/REDIM */
    qbrt_str *hold; /* made by the first qbrt_arr_pin() of data; has the pins */
} qbrt_array;

/* The unallocated state. */
void qbrt_arr_init(qbrt_array *a, int32_t ndims, int32_t elsize, int32_t is_str);
void qbrt_arr_init_udt(qbrt_array *a, int32_t ndims, int32_t elsize, qbrt_udt_ops *ops);
/* elem, whose memory in the array is not freed before the mark's temporaries are */
void *qbrt_arr_pin(qbrt_array *a, void *elem);
void qbrt_arr_drop(qbrt_str *hold); /* its last pin is gone: frees that memory */
/* DIM: bounds are (lower, upper) pairs in subscript order. Error 10 if the
 * array is already allocated. */
void qbrt_arr_dim(qbrt_array *a, int32_t is_static, const int64_t *bounds);
/* REDIM: error 10 for a static array; otherwise the old elements are freed
 * and new zeroed ones allocated. */
void qbrt_arr_redim(qbrt_array *a, const int64_t *bounds);
/* REDIM _PRESERVE: as REDIM, but the first min(old, new) elements in memory
 * order are kept (an unallocated array is just allocated). */
void qbrt_arr_redim_preserve(qbrt_array *a, const int64_t *bounds);
void qbrt_arr_erase(qbrt_array *a);
void qbrt_arr_free(qbrt_array *a); /* a local array at the end of its SUB/FUNCTION */
/* _MEM(array) and _MEM(array(subscripts)) (func__mem in the code qb64pe
 * generates): the block from element number first (0-based, in storage order)
 * to the end of the array. qb64pe writes the element number twice, for the
 * offset and for the size, so its subscripts run twice: the caller passes it
 * as first and first2 (conformance/mem_type_element_subscripts). type is the
 * QBRT_MEMT_* code of the element type without the array bit. */
struct qbrt_mem qbrt_arr_mem(qbrt_array *a, int64_t first, int64_t first2, int64_t type);
/* The bytes of all elements; 0 for an array that is not allocated. */
int64_t qbrt_arr_bytes(const qbrt_array *a);
/* func_lbound / func_ubound: error 9 for a dimension out of range or an
 * array that is not allocated. */
int64_t qbrt_lbound(qbrt_array *a, int32_t dim);
int64_t qbrt_ubound(qbrt_array *a, int32_t dim);

/* array_check in qb64pe's generated code: the offset of a subscript from the
 * lower bound, error 9 (and 0) when it is outside the dimension. The error
 * is recorded inline, as qbrt_error() records it: an out-of-line call there
 * would make the C compiler reload every array descriptor after each
 * subscript (#166). */
static inline int64_t qbrt_arr_check(int64_t off, int64_t n) {
    if ((uint64_t)off < (uint64_t)n)
        return off;
    if (!qbrt_new_error)
        qbrt_new_error = 9;
    return 0;
}

/* 1 when the offset is still inside after a FUNCTION may have changed the array; else error 9,
 * and nothing may be stored (qb64pe writes behind the array's memory). */
static inline int qbrt_arr_has(int64_t off, int64_t n) {
    if ((uint64_t)off < (uint64_t)n)
        return 1;
    if (!qbrt_new_error)
        qbrt_new_error = 9;
    return 0;
}

/* An element of a _BIT * n array, one uint64_t per element. qb64pe packs the
 * elements and reads and writes each through the 64 bits at its first byte
 * (libqb/src/bitops.cpp getbits, getubits, setbits), so element i keeps only
 * its low 64 - (i * n & 7) bits when that is fewer than n (conformance/bit_arrays).
 * The store keeps those bits; the reads sign-extend from bit n - 1 or not. */
static inline void qbrt_bits_set(int32_t n, uint64_t *data, int64_t i, int64_t val) {
    int32_t keep = 64 - (int32_t)(((uint64_t)i * (uint64_t)n) & 7);
    if (keep > n)
        keep = n;
    data[i] = keep >= 64 ? (uint64_t)val : (uint64_t)val & (((uint64_t)1 << keep) - 1);
}
static inline uint64_t qbrt_ubits_get(const uint64_t *data, int64_t i) {
    return data[i];
}
static inline int64_t qbrt_bits_get(int32_t n, const uint64_t *data, int64_t i) {
    uint64_t v = data[i];
    if (n < 64 && (v >> (n - 1)) & 1)
        v |= ~(((uint64_t)1 << n) - 1);
    return (int64_t)v;
}

/* LBOUND/UBOUND of an array element of a TYPE: bound[dim - 1], or error 9
 * and 0 for a dimension it does not have (udt_array_bound_N in qb64pe's
 * generated code). */
static inline int64_t qbrt_udt_bound(int64_t dim, int32_t ndims, const int64_t *bound) {
    if (dim >= 1 && dim <= ndims)
        return bound[dim - 1];
    qbrt_error(9);
    return 0;
}

#include "qbrt_mem.h"
#include "../gfx/qbrt_gfx.h"
#include "../lib/qbrt_lib.h"

#endif
