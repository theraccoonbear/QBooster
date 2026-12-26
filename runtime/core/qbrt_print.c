/* PRINT, as qb64pe compiles it (xprint in qb64pe.bas): each item is fitted on
 * the row (makefit) and printed (qbs_print), ',' is tab(), and the statement
 * ends with a new line unless it ends with ';' or ','. Like qbs_print(),
 * nothing is written while an error is pending.
 *
 * On the console (qb64pe 4.5.0 $CONSOLE:ONLY on Linux) the text goes to the
 * stream: no wrapping at 80 columns, the ',' separator writes one space
 * (conformance/print_separators.bas), and the text ends at its first NUL byte
 * (qbs_print hands a C string to std::cout; conformance/string_compare.bas).
 * On any other page or image it goes through the image's text cursor
 * (runtime/gfx/qbrt_text.c). */
#include "qbrt.h"
#include "../platform.h"
#include "../gfx/qbrt_gfx.h"

#include <string.h>

static void console_text(const qbrt_str *s) {
    const char *nul = memchr(s->chr, 0, (size_t)s->len);
    size_t n = nul ? (size_t)(nul - s->chr) : (size_t)s->len;
    if (n)
        qbrt_plat_console_write(s->chr, n);
}

void qbrt_print(qbrt_str *s) {
    if (qbrt_new_error)
        return;
    if (qbrt_gfx_print_to_console()) {
        if (s->len)
            console_text(s);
        return;
    }
    qbrt_gfx_page_makefit(s->len);
    qbrt_gfx_page_print(s->chr, s->len, 0);
}

void qbrt_print_num(qbrt_str *s) {
    if (qbrt_new_error)
        return;
    if (!qbrt_gfx_print_to_console()) {
        /* the number and its space are one item; printing them in two calls
         * leaves the cursor where one call does */
        qbrt_gfx_page_makefit(s->len + 1);
        qbrt_gfx_page_print(s->chr, s->len, 0);
        qbrt_gfx_page_print(" ", 1, 0);
        return;
    }
    if (s->len)
        console_text(s);
    /* qb64pe prints qbs_str(x) + " " as one string: a NUL inside the number
     * text (infinities and NaN, whose formatter output carries NULs from its
     * work buffer) hides the space too (conformance/pow_inf_print.bas). */
    if (!memchr(s->chr, 0, (size_t)s->len))
        qbrt_plat_console_write(" ", 1);
}

void qbrt_print_tab(void) {
    if (qbrt_new_error)
        return;
    if (qbrt_gfx_print_to_console())
        qbrt_plat_console_write(" ", 1);
    else
        qbrt_gfx_page_tab();
}

void qbrt_print_raw(qbrt_str *s, int32_t newline) {
    if (qbrt_new_error)
        return;
    if (!qbrt_gfx_print_to_console()) {
        qbrt_gfx_page_print(s->chr, s->len, newline);
        return;
    }
    if (s->len)
        console_text(s);
    if (newline)
        qbrt_plat_console_write("\n", 1);
}

/* func_tab: spaces up to column pos, on the next line (CR first) when the cursor
 * is past it; div is 1 for every page the runtime prints to */
static qbrt_str *tab_from(int32_t cursor, int32_t w, int32_t pos, const char *cr) {
    if (pos < -32768 || pos > 32767) {
        qbrt_error(6);
        return qbrt_space(0);
    }
    if (pos > w)
        pos %= w;
    if (pos < 1)
        pos = 1;
    if (cursor <= pos)
        return qbrt_space(pos - cursor);
    int32_t n = (int32_t)strlen(cr);
    qbrt_str *r = qbrt_space(n + pos - 1);
    memcpy(r->chr, cr, (size_t)n);
    return r;
}

/* tab_spc_cr_size 2 and tab_fileno: set for the whole of a PRINT # or WRITE #
 * statement, so that a TAB or SPC anywhere in it, a FUNCTION an item calls
 * included, counts in the file (conformance/file_number_once) */
static int file_ctx;
static int32_t file_ctx_no;

int32_t qbrt_file_ctx_begin(int32_t fileno) {
    file_ctx = 1;
    file_ctx_no = fileno;
    return fileno;
}

void qbrt_file_ctx_end(void) {
    file_ctx = 0;
}

/* the file's column, any width; a file number that names no open file counts
 * from column 1 without an error */
static qbrt_str *tab_file(int32_t pos) {
    int32_t column = qbrt_file_column(file_ctx_no);
    return tab_from(column ? column : 1, 2147483647, pos, "\r\n");
}

qbrt_str *qbrt_tab(int32_t pos) {
    int32_t column, width;
    if (qbrt_new_error)
        return qbrt_space(0);
    if (file_ctx)
        return tab_file(pos);
    if (qbrt_gfx_text_cursor("TAB", &column, &width) < 0)
        return qbrt_space(0);
    return tab_from(column, width, pos, "\r");
}

static int32_t spc_count(int32_t spaces) {
    if (spaces < -32768 || spaces > 32767) {
        qbrt_error(6);
        return -1;
    }
    return spaces < 0 ? 0 : spaces;
}

/* func_spc: count spaces MOD the width; past the end of the row a CR and the
 * spaces left over */
qbrt_str *qbrt_spc(int32_t spaces) {
    int32_t column, width;
    if (qbrt_new_error || (spaces = spc_count(spaces)) < 0)
        return qbrt_space(0);
    if (file_ctx)
        return qbrt_space(spaces);
    if (qbrt_gfx_text_cursor("SPC", &column, &width) < 0)
        return qbrt_space(0);
    int32_t left = width - column + 1;
    spaces %= width;
    if (left >= spaces)
        return qbrt_space(spaces);
    qbrt_str *r = qbrt_space(1 + spaces - left);
    r->chr[0] = '\r';
    return r;
}

void qbrt_print_newline(void) {
    if (qbrt_new_error)
        return;
    if (qbrt_gfx_print_to_console())
        qbrt_plat_console_write("\n", 1);
    else
        qbrt_gfx_page_print("", 0, 1);
}

/* _ECHO text$: the text and a newline on the console page whatever _DEST is
 * (sub__echo; conformance/console_echo) */
void qbrt_echo(qbrt_str *s) {
    int32_t prev;
    if (qbrt_new_error)
        return;
    prev = qbrt_dest_get();
    qbrt_dest(qbrt_console());
    qbrt_print(s);
    qbrt_print_newline();
    qbrt_dest(prev);
}

/* _CONTROLCHR {ON | OFF}: the flag is kept for _CONTROLCHR; the console
 * writes control characters through whichever way it is set
 * (conformance/console_controlchr) */
static int32_t controlchr_off;

void qbrt_controlchr_set(int32_t off) { controlchr_off = off; }

int32_t qbrt_controlchr(void) { return controlchr_off ? -1 : 0; }

/* _LOGTRACE, _LOGINFO, _LOGWARN, _LOGERROR: logging is off unless the program
 * is started with a log handler in its environment, which the runtime does not
 * read, so the message is dropped and _LOGMINLEVEL is 5 (func__logminlevel;
 * conformance/console_log) */
void qbrt_log_message(qbrt_str *s) { (void)s; }

int32_t qbrt_logminlevel(void) { return 5; }

/* The native console window rows (docs/platforms.md, ADR-1343): there is no
 * window to change on a Linux console, so the statements do nothing and the
 * input functions report no event (conformance/console_window) */
void qbrt_console_title(qbrt_str *s) { (void)s; }

void qbrt_console_font(qbrt_str *name, int32_t size) {
    (void)name;
    (void)size;
}

void qbrt_console_cursor(int32_t size, int32_t passed) {
    (void)size;
    (void)passed;
}

int32_t qbrt_consoleinput(void) { return 0; }

int32_t qbrt_cinp(void) { return 0; }
