/* Runtime errors, ON ERROR GOTO and RESUME, after libqb's error_handle.cpp.
 *
 * A failing call records the error in qbrt_new_error and returns; calls
 * with side effects do nothing while an error is pending. After each
 * statement the generated code calls qbrt_check(). With an ON ERROR
 * handler set, qbrt_check() re-enters the module-level code with
 * qbrt_err_dispatch naming the handler, as fix_error() re-enters QBMAIN:
 * RESUME NEXT returns from that call to the statement after the failing
 * one, RESUME label jumps within it, and RESUME (retry) returns with
 * qbrt_retry set, so the generated code jumps back to the start of the
 * failing statement (libqb's error_retry). Errors inside SUBs and FUNCTIONs
 * reach the same handler (conformance/on_error.bas).
 *
 * Without a handler qb64pe shows "Continue?" and, in a console program at
 * end of input, loops forever. This runtime writes the error through qbrt_plat_error_write() and
 * exits with status 1 instead (docs/adr/0006-runtime-errors-reenter-module-code.md). */
#include "qbrt.h"
#include "../platform.h"
#include "../gfx/qbrt_gfx.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int32_t qbrt_new_error;
int qbrt_err_dispatch;

static void (*error_entry)(void);
static int handler;      /* ON ERROR GOTO target, 0 none */
static int handling;     /* inside the handler, before RESUME */
static uint32_t err_num; /* ERR */
double qbrt_last_line;   /* libqb's last_line */
static double err_erl;   /* ERL: error_erl, kept after RESUME */
static int32_t err_line, err_incl_line;
static const char *err_incl_file = "";

/* human_error() in error_handle.cpp */
static const char *message(int32_t code) {
    switch (code) {
    case 0: return "No error";
    case 1: return "NEXT without FOR";
    case 2: return "Syntax error";
    case 3: return "RETURN without GOSUB";
    case 4: return "Out of DATA";
    case 5: return "Illegal function call";
    case 6: return "Overflow";
    case 7: return "Out of memory";
    case 8: return "Label not defined";
    case 9: return "Subscript out of range";
    case 10: return "Duplicate definition";
    case 12: return "Illegal in direct mode";
    case 13: return "Type mismatch";
    case 14: return "Out of string space";
    case 16: return "String formula too complex";
    case 17: return "Cannot continue";
    case 18: return "Function not defined";
    case 19: return "No RESUME";
    case 20: return "RESUME without error";
    case 24: return "Device timeout";
    case 25: return "Device fault";
    case 26: return "FOR without NEXT";
    case 27: return "Out of paper";
    case 29: return "WHILE without WEND";
    case 30: return "WEND without WHILE";
    case 33: return "Duplicate label";
    case 35: return "Subprogram not defined";
    case 37: return "Argument-count mismatch";
    case 38: return "Array not defined";
    case 40: return "Variable required";
    case 50: return "FIELD overflow";
    case 51: return "Internal error";
    case 52: return "Bad file name or number";
    case 53: return "File not found";
    case 54: return "Bad file mode";
    case 55: return "File already open";
    case 56: return "FIELD statement active";
    case 57: return "Device I/O error";
    case 58: return "File already exists";
    case 59: return "Bad record length";
    case 61: return "Disk full";
    case 62: return "Input past end of file";
    case 63: return "Bad record number";
    case 64: return "Bad file name";
    case 67: return "Too many files";
    case 68: return "Device unavailable";
    case 69: return "Communication-buffer overflow";
    case 70: return "Permission denied";
    case 71: return "Disk not ready";
    case 72: return "Disk-media error";
    case 73: return "Feature unavailable";
    case 74: return "Rename across disks";
    case 75: return "Path/File access error";
    case 76: return "Path not found";
    case 258: return "Invalid handle";
    case 300: return "Memory region out of range";
    case 301: return "Invalid size";
    case 302: return "Source memory region out of range";
    case 303: return "Destination memory region out of range";
    case 304: return "Source and destination memory regions out of range";
    case 305: return "Source memory has been freed";
    case 306: return "Destination memory has been freed";
    case 307: return "Memory already freed";
    case 308: return "Memory has been freed";
    case 309: return "Memory not initialized";
    case 310: return "Source memory not initialized";
    case 311: return "Destination memory not initialized";
    case 312: return "Source and destination memory not initialized";
    case 313: return "Source and destination memory have been freed";
    case 314: return "_ASSERT failed";
    case 315: return "_ASSERT failed (check console for description)";
    default: return "Unprintable error";
    }
}

/* The error report goes out through the platform (stderr on the headless
 * backend), apart from program output. */
static void error_text(const char *s) {
    qbrt_plat_error_write(s, strlen(s));
}

/* The critical errors of error() in error_handle.cpp, with the messages it
 * passes to gui_alert() (conformance/err_critical_*). */
static const char *critical_message(int code) {
    if (code == 257 || (code >= 502 && code <= 518))
        return "Out of memory";
    switch (code) {
    case 11: return "Division by zero";
    case 256: return "Out of stack space";
    case 259: return "Cannot find dynamic library file";
    case 260:
    case 261: return "Sub/Function does not exist in dynamic library";
    case 270: return "_GL command called outside of SUB _GL's scope";
    case 271: return "END/SYSTEM called within SUB _GL's scope";
    default: return NULL;
    }
}

/* qbrt_arr_check() in qbrt.h records error 9 inline the same way.
 * A critical error ends the program at once, whatever is pending and with
 * or without ON ERROR, as error() does: gui_alert() writes
 * "\nRuntime error: MESSAGE\n" to stderr before its dialog. */
void qbrt_error(int code) {
    const char *crit = critical_message(code);
    if (crit) {
        qbrt_plat_shutdown();
        error_text("\nRuntime error: ");
        error_text(crit);
        error_text("\n");
        qbrt_exit(1);
    }
    if (!qbrt_new_error)
        qbrt_new_error = code;
}

/* qbx.cpp division_by_zero_handler: error(11) */
void qbrt_div_zero(void) {
    qbrt_error(11);
    qbrt_exit(1);
}

void qbrt_set_error_entry(void (*entry)(void)) {
    error_entry = entry;
}

/* qb64pe's error_handler_history: ON ERROR GOTO _NEWHANDLER pushes the
 * handler in force, _LASTHANDLER pops it (none: no handler), ON ERROR GOTO 0
 * clears the history and a plain ON ERROR GOTO label leaves it alone
 * (conformance/error_handler_history). */
static int *history;
static int nhistory, history_cap;

void qbrt_on_error_goto(int h) {
    handler = h;
    if (!h)
        nhistory = 0;
}

void qbrt_on_error_newhandler(int h) {
    if (nhistory == history_cap) {
        history_cap = history_cap ? history_cap * 2 : 16;
        history = realloc(history, (size_t)history_cap * sizeof *history);
        if (!history)
            abort();
    }
    history[nhistory++] = handler;
    handler = h;
}

void qbrt_on_error_lasthandler(void) {
    handler = nhistory ? history[--nhistory] : 0;
}

void qbrt_check(int line, int incl_line, const char *incl_file) {
    int32_t code = qbrt_new_error;
    if (!code)
        return;
    qbrt_new_error = 0;
    err_line = line;
    err_incl_line = incl_line;
    err_incl_file = incl_file ? incl_file : "";
    if (!handler || handling || !error_entry || (code >= 300 && code <= 315)) {
        qbrt_plat_shutdown();
        char num[16];
        snprintf(num, sizeof num, "%d", (int)code);
        error_text("Unhandled Error #");
        error_text(num);
        error_text("\nLine: ");
        snprintf(num, sizeof num, "%d", incl_line ? incl_line : line);
        error_text(num);
        error_text(" (in ");
        error_text(incl_line ? err_incl_file : "main module");
        error_text(")\n");
        error_text(message(code));
        error_text("\n");
        qbrt_exit(1);
    }
    err_num = (uint32_t)code;
    err_erl = qbrt_last_line;
    handling = 1;
    qbrt_err_dispatch = handler;
    error_entry();
}

int qbrt_resume(void) {
    if (!handling) {
        qbrt_error(20);
        return 0;
    }
    handling = 0;
    err_num = 0;
    return 1;
}

int qbrt_retry;

int qbrt_resume_retry(void) {
    if (!qbrt_resume())
        return 0;
    qbrt_retry = 1;
    return 1;
}

uint32_t qbrt_err(void) {
    return err_num;
}

double qbrt_erl(void) {
    return err_erl;
}

int32_t qbrt_errorline(void) {
    return err_line;
}

int32_t qbrt_inclerrorline(void) {
    return err_incl_line;
}

qbrt_str *qbrt_inclerrorfile(void) {
    const char *p = err_incl_file;
    int32_t n = 0;
    while (p[n])
        n++;
    return qbrt_str_lit(p, n);
}

qbrt_str *qbrt_errormessage(int32_t code, int32_t passed) {
    if (!passed)
        code = (int32_t)err_num;
    const char *m = message(code);
    int32_t n = 0;
    while (m[n])
        n++;
    return qbrt_str_lit(m, n);
}

int32_t qbrt_asserts;

/* sub__assert: with a console and a message, the message goes to the console
 * as sub__echo writes it, whatever _DEST is, then error 315; otherwise 314.
 * Both are critical (conformance/assert_*.bas). */
void qbrt_assert(int32_t cond, qbrt_str *msg, int32_t passed) {
    if (!qbrt_asserts || cond)
        return;
    if (qbrt_gfx_has_console() && passed) {
        if (!qbrt_new_error) {
            int32_t dest = qbrt_dest_get();
            qbrt_dest(qbrt_console());
            qbrt_print(msg);
            qbrt_print_newline();
            qbrt_dest(dest);
        }
        qbrt_error(315);
        return;
    }
    qbrt_error(314);
}

/* A form the runtime does not implement yet: fail fast rather than behave
 * differently from qb64pe. */
void qbrt_unimplemented(const char *what) {
    qbrt_plat_shutdown();
    error_text("qbrt: not implemented: ");
    error_text(what);
    error_text("\n");
    qbrt_exit(1);
}
