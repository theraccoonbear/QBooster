/* Files and the process environment.
 *
 * Error numbers and line handling follow QB64-PE 4.5.0's libqb on Linux:
 * sub_open(), gfs_open() (GFS_C), sub_close(), sub_file_print(),
 * sub_file_line_input_string(), sub_file_input_string(), func_file_input_float(),
 * func_file_input_int64(), func_file_input_uint64(), n_inputnumberfromfile(), func_input(), func_eof(), func_lof(),
 * sub_get(), sub_get2(), sub_put(), sub_put2(), sub_seek(), func_seek(), func_loc(),
 * func_freefile() in internal/c/libqb.cpp and gfs_read(), gfs_write(), gfs_setpos() in libqb/src/gfs.cpp;
 * sub_kill(), sub_name(), sub_mkdir(), func__fileexists(), func__direxists(),
 * func__files(), func__startdir(), func__cwd(), sub_chdir() in libqb/src/filesystem.cpp;
 * func__readfile(), sub__writefile() in libqb.cpp;
 * func_command(), func_environ(), sub_environ(), func__os(); sub_shell(), sub_shell2(),
 * func_shell(), func__shellhide() in libqb/src/shell.cpp.
 * Pinned by conformance/file_io.bas, file_errors.bas, environ.bas, write_*.bas, input_*.bas,
 * input_dollar_*.bas, random_*.bas, binary_getput.bas and seek_modes.bas.
 * The host is reached only through platform.h. */
#include "qbrt.h"
#include "../platform.h"
#include "qbrt_number.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { T_RANDOM = 1, T_BINARY = 2, T_INPUT = 3, T_OUTPUT = 4 };

typedef struct {
    int used;
    int handle;
    int type;
    int append; /* APPEND: every write goes to the end of the file */
    int can_read, can_write;
    int64_t reclen; /* RANDOM */
    int64_t pos;
    int column;
    int eof_passed;
    int64_t id;                /* unique per OPEN: a FIELD link names it */
    unsigned char *fbuf;       /* RANDOM: the record buffer of FIELD, GET and PUT without a variable */
    struct qbrt_str **fstr;    /* the strings FIELD mirrors */
    int nfstr, cfstr;
} File;

static int64_t file_ids;
static File *files;
static int nfiles;

static char *cstr(qbrt_str *s) {
    char *p = malloc((size_t)s->len + 1);
    if (!p)
        abort();
    memcpy(p, s->chr, (size_t)s->len);
    p[s->len] = 0;
    return p;
}

/* A file or directory name for the host: the name with its separators made
 * the host's, as libqb's filepath_fix_directory does for every file statement
 * and function (docs/adr/1573-backslash-path-separator.md). */
static char *path_cstr(qbrt_str *s) {
    char *p = cstr(s);
    qbrt_plat_path_fix(p);
    return p;
}

static File *file_get(int32_t n) {
    if (n < 1 || n > nfiles || !files[n - 1].used)
        return NULL;
    return &files[n - 1];
}

int32_t qbrt_file_column(int32_t fileno) {
    File *f = file_get(fileno);
    return f ? f->column : 0;
}

static File *file_slot(int32_t n) {
    if (n > nfiles) {
        int nn = n + 16;
        files = realloc(files, (size_t)nn * sizeof *files);
        if (!files)
            abort();
        memset(files + nfiles, 0, (size_t)(nn - nfiles) * sizeof *files);
        nfiles = nn;
    }
    return &files[n - 1];
}

/* gfs_open's std::fstream modes (GFS_C, which ignores the lock clauses) as
 * platform flags: access 1 read, 2 write, 3 both; how 2 truncates. Read with
 * truncation is no valid mode: -1. */
static int gfs_flags(int access, int how) {
    if (how == 2)
        return access == 1 ? -1
               : access == 2 ? QBRT_FILE_WRITE | QBRT_FILE_CREATE | QBRT_FILE_TRUNCATE
                             : QBRT_FILE_READ | QBRT_FILE_WRITE | QBRT_FILE_CREATE | QBRT_FILE_TRUNCATE;
    return access == 1 ? QBRT_FILE_READ
           : access == 2 ? QBRT_FILE_WRITE | QBRT_FILE_CREATE | QBRT_FILE_APPEND
                         : QBRT_FILE_READ | QBRT_FILE_WRITE;
}

/* sub_open with gfs_open: the mode gives the access and how the file is
 * created (how 0: never, 1: if missing, 2: and truncated); ACCESS (1 READ
 * WRITE, 2 READ, 3 WRITE) replaces the access. gfs_open tries the file as it
 * is, then, if it may create it, creates it with std::ofstream (which
 * truncates a file that exists) and tries again; a failure is "Bad file name"
 * where it may create, else "File not found". ACCESS WRITE opens in append
 * mode, so every write goes to the end. An INPUT file that cannot be read and
 * is not empty stays open with error 75, from sub_open's read of its first byte
 * (conformance/open_access). LEN = 0 or below -1 is error 5 before anything
 * else, in any mode; a RANDOM file's records are 128 bytes unless LEN gives
 * another length (-1 keeps 128). */
/* OPEN mode$, [#]n, name$ [, reclen] (libqb sub_open_gwbasic): the first
 * character of mode$, case-folded by clearing bit 5, is R, B, I, O or A (the
 * numbers 1 to 5 of sub_open's types); an empty or any other mode$ is error 54
 * (conformance/open_legacy_mode_errors). */
void qbrt_open_gw(qbrt_str *modestr, int32_t fileno, qbrt_str *name, int64_t reclen, int32_t passed) {
    if (qbrt_new_error)
        return;
    int mode = 0;
    if (modestr->len) {
        switch (modestr->chr[0] & 223) {
        case 'R': mode = 1; break;
        case 'B': mode = 2; break;
        case 'I': mode = 3; break;
        case 'O': mode = 4; break;
        case 'A': mode = 5; break;
        }
    }
    if (!mode) {
        qbrt_error(54);
        return;
    }
    qbrt_open(name, mode, 0, fileno, reclen, passed);
}

void qbrt_open(qbrt_str *name, int32_t mode, int32_t access, int32_t fileno, int64_t reclen, int32_t passed) {
    if (qbrt_new_error)
        return;
    if (passed && (reclen == 0 || reclen < -1)) {
        qbrt_error(5);
        return;
    }
    if (fileno < 1) {
        qbrt_error(52);
        return;
    }
    if (file_get(fileno)) {
        qbrt_error(55);
        return;
    }
    int g_access = mode <= 2 ? 3 : mode == 3 ? 1 : 2;
    int how = mode <= 2 ? 3 : mode == 3 ? 0 : mode == 4 ? 2 : 1;
    if (access)
        g_access = access == 1 ? 3 : access == 2 ? 1 : 2;
    if (access && how == 3)
        how = 1;
    int flags = gfs_flags(g_access, how);
    char *path = path_cstr(name);
    int h = QBRT_PE_NOT_FOUND;
    if (name->len) {
        if (flags >= 0)
            h = qbrt_plat_file_open(path, flags);
        if (h < 0 && how) {
            int c = qbrt_plat_file_open(path, QBRT_FILE_WRITE | QBRT_FILE_CREATE | QBRT_FILE_TRUNCATE);
            if (c >= 0) {
                qbrt_plat_file_close(c);
                if (flags >= 0)
                    h = qbrt_plat_file_open(path, flags);
            }
        }
    }
    free(path);
    if (h < 0) {
        qbrt_error(how ? 64 : 53);
        return;
    }
    File *f = file_slot(fileno);
    memset(f, 0, sizeof *f);
    f->used = 1;
    f->id = ++file_ids;
    f->handle = h;
    f->type = mode == 5 ? T_OUTPUT : mode;
    f->append = (flags & QBRT_FILE_APPEND) != 0;
    f->can_read = (flags & QBRT_FILE_READ) != 0;
    f->can_write = (flags & QBRT_FILE_WRITE) != 0;
    f->column = 1;
    if (mode == T_RANDOM)
        f->reclen = passed && reclen != -1 ? reclen : 128;
    if (mode == 5) {
        int64_t size = qbrt_plat_file_size(h);
        if (size > 0)
            f->pos = size;
    }
    if (mode == T_INPUT && !f->can_read && qbrt_plat_file_size(h) > 0)
        qbrt_error(75);
}

/* gfs_setpos: a position within the file clears the end-of-file flag, so
 * sub_open's check of a leading CHR$(26) leaves EOF() at 0 (input_dollar_text). */
static void set_pos(File *f, int64_t pos) {
    f->pos = pos;
    if (pos <= qbrt_plat_file_size(f->handle))
        f->eof_passed = 0;
}

static void close_one(File *f) {
    qbrt_plat_file_close(f->handle);
    free(f->fbuf);
    free(f->fstr);
    f->fbuf = NULL;
    f->fstr = NULL;
    f->nfstr = f->cfstr = 0;
    f->used = 0;
}

void qbrt_close(int32_t fileno, int32_t passed) {
    if (qbrt_new_error)
        return;
    if (!passed) {
        for (int i = 0; i < nfiles; i++)
            if (files[i].used)
                close_one(&files[i]);
        return;
    }
    File *f = file_get(fileno);
    if (f)
        close_one(f);
}

/* gfs_write: at the position, which SEEK may have moved, except in APPEND
 * (std::ios::app), where it still advances by what was written (seek_modes). */
static int write_bytes(File *f, const void *data, size_t n) {
    int64_t at = f->append ? -1 : f->pos;
    if (qbrt_plat_file_write(f->handle, at, data, n) < 0) {
        qbrt_error(75);
        return -1;
    }
    f->pos += (int64_t)n;
    return 0;
}

void qbrt_file_print(int32_t fileno, qbrt_str *s, int32_t extraspace, int32_t tab, int32_t newline) {
    static const char spaces[] = "                ";
    if (qbrt_new_error)
        return;
    File *f = file_get(fileno);
    if (!f) {
        qbrt_error(52);
        return;
    }
    if (f->type != T_OUTPUT) {
        qbrt_error(54);
        return;
    }
    if (!f->can_write) {
        qbrt_error(75);
        return;
    }
    if (write_bytes(f, s->chr, (size_t)s->len))
        return;
    for (int32_t i = 0; i < s->len; i++) {
        char c = s->chr[i];
        if (c != 13 && c != 10)
            f->column++;
        else if (c == 13)
            f->column = 1;
    }
    int nspaces = 0;
    if (extraspace) {
        nspaces++;
        f->column++;
    }
    if (tab) {
        nspaces++;
        f->column++;
        int x = (f->column - 1) % 14;
        if (x) {
            nspaces += 14 - x;
            f->column += 14 - x;
        }
    }
    if (nspaces && write_bytes(f, spaces, (size_t)nspaces))
        return;
    if (newline) {
        if (write_bytes(f, "\r\n", 2))
            return;
        f->column = 1;
    }
}

/* file_input_chr: the next byte, or -1 at end of file (CHR$(26) counts as
 * the end and is not consumed). */
static int input_chr(File *f) {
    unsigned char c;
    long n = qbrt_plat_file_read(f->handle, f->pos, &c, 1);
    if (n < 0) {
        qbrt_error(75);
        return -2;
    }
    if (n == 0) {
        f->eof_passed = 1;
        return -1;
    }
    f->pos++;
    f->eof_passed = 0;
    if (c == 26) {
        f->pos--;
        f->eof_passed = 1;
        return -1;
    }
    return c;
}

/* file_line_input_string_character: a line ends at CR, LF, a CR LF or
 * LF CR pair, or the end of the file. */
static void line_input_text(File *f, qbrt_str *dst) {
    int c = input_chr(f);
    if (c == -2)
        return;
    qbrt_str *line = qbrt_str_lit("", 0);
    if (c == -1) {
        qbrt_str_set(dst, line);
        qbrt_error(62);
        return;
    }
    size_t cap = 64, n = 0;
    char *buf = malloc(cap);
    if (!buf)
        abort();
    while (c != -1 && c != 10 && c != 13) {
        if (n == cap) {
            cap *= 2;
            buf = realloc(buf, cap);
            if (!buf)
                abort();
        }
        buf[n++] = (char)c;
        c = input_chr(f);
        if (c == -2) {
            free(buf);
            return;
        }
    }
    if (c == 10 || c == 13) {
        int next = input_chr(f);
        if (next >= 0) {
            if ((c == 10 && next != 13) || (c == 13 && next != 10)) {
                f->pos--;
            } else {
                next = input_chr(f);
                if (next >= 0)
                    f->pos--;
            }
        }
    }
    qbrt_str_set(dst, qbrt_str_lit(buf, (int32_t)n));
    free(buf);
}

/* libqb file_line_input_string_binary, step for step (line_input_binary_ends): the
 * line is looked for in a buffer of 512 bytes that grows by 512. With no LF in the
 * buffer, once the buffer reaches (or stops one byte short of) the end of the file
 * the buffer is the line, CR kept, and the file is at its end. A line whose LF
 * leaves two bytes or fewer after it also puts the file at its end and sets EOF. */
static void line_input_binary(File *f, qbrt_str *dst) {
    int64_t start = f->pos + 1, size = qbrt_plat_file_size(f->handle);
    if (start > size) {
        qbrt_error(62);
        return;
    }
    int64_t bufsize = 512, n;
    char *buf = NULL;
    for (;;) {
        if (start + bufsize > size)
            bufsize = size - start + 1;
        buf = realloc(buf, (size_t)bufsize);
        if (!buf)
            abort();
        memset(buf, 0, (size_t)bufsize);
        qbrt_plat_file_read(f->handle, start - 1, buf, (size_t)bufsize);
        char *lf = memchr(buf, 10, (size_t)bufsize);
        if (lf) {
            n = lf - buf;
            break;
        }
        if (start + bufsize >= size) {
            f->pos = size;
            f->eof_passed = 1;
            qbrt_str_set(dst, qbrt_str_lit(buf, (int32_t)bufsize));
            free(buf);
            return;
        }
        bufsize += 512;
    }
    if (start + n + 2 >= size) {
        f->pos = size;
        f->eof_passed = 1;
    } else {
        f->pos = start + n;
        f->eof_passed = 0;
    }
    if (n && buf[n - 1] == '\r')
        n--;
    qbrt_str_set(dst, qbrt_str_lit(buf, (int32_t)n));
    free(buf);
}

void qbrt_file_line_input(int32_t fileno, qbrt_str *dst) {
    if (qbrt_new_error)
        return;
    File *f = file_get(fileno);
    if (!f) {
        qbrt_error(52);
        return;
    }
    if (!f->can_read) {
        qbrt_error(75);
        return;
    }
    if (f->type == T_BINARY)
        line_input_binary(f, dst);
    else if (f->type == T_INPUT)
        line_input_text(f, dst);
    else
        qbrt_error(54);
}

/* ---- GET, PUT, SEEK, LOC (sub_get, sub_get2, sub_put, sub_put2, sub_seek,
 * func_seek, func_loc; random_*.bas, binary_getput.bas, seek_modes.bas) */

/* The checks GET and PUT make first: 52, then 54 for a file that is not
 * RANDOM or BINARY, then 75. */
static File *getput_file(int32_t fileno, int write) {
    File *f = file_get(fileno);
    if (!f) {
        qbrt_error(52);
        return NULL;
    }
    if (f->type > T_BINARY) {
        qbrt_error(54);
        return NULL;
    }
    if (write ? !f->can_write : !f->can_read) {
        qbrt_error(75);
        return NULL;
    }
    return f;
}

/* Where GET or PUT starts: at a passed record number (RANDOM) or 1-based
 * byte position (BINARY), below 1 being error 63, else at the current
 * position. An element longer than a RANDOM record is error 59 first. */
static int getput_start(File *f, int64_t len, int64_t pos, int32_t passed, int64_t *start) {
    if (f->type == T_RANDOM && len > f->reclen) {
        qbrt_error(59);
        return -1;
    }
    if (passed) {
        pos--;
        if (pos < 0) {
            qbrt_error(63);
            return -1;
        }
        set_pos(f, f->type == T_RANDOM ? pos * f->reclen : pos);
    }
    *start = f->pos;
    return 0;
}

/* gfs_read: the bytes there and zeros after them; a short read sets EOF.
 * The number of bytes read, or -1 after an error. */
static int64_t read_here(File *f, void *data, int64_t len) {
    long got = len ? qbrt_plat_file_read(f->handle, f->pos, data, (size_t)len) : 0;
    if (got < 0) {
        qbrt_error(75);
        return -1;
    }
    memset((char *)data + got, 0, (size_t)(len - got));
    f->pos += got;
    f->eof_passed = got < len;
    return got;
}

/* sub_get: a RANDOM element shorter than the record moves the position to
 * the next record, unless the read came up short. */
int32_t qbrt_get_bytes(int32_t fileno, int64_t pos, void *data, int64_t len, int32_t passed) {
    if (qbrt_new_error)
        return 0;
    File *f = getput_file(fileno, 0);
    int64_t start;
    if (!f || getput_start(f, len, pos, passed, &start))
        return 0;
    int64_t got = read_here(f, data, len);
    if (got < 0)
        return 0;
    if (f->type == T_RANDOM && got == len && len < f->reclen)
        set_pos(f, start + f->reclen);
    return 1;
}

/* sub_put: a RANDOM element shorter than the record moves the position to
 * the next record, past the end of the file if need be. */
void qbrt_put_bytes(int32_t fileno, int64_t pos, const void *data, int64_t len, int32_t passed) {
    if (qbrt_new_error)
        return;
    File *f = getput_file(fileno, 1);
    int64_t start;
    if (!f || getput_start(f, len, pos, passed, &start))
        return;
    if (write_bytes(f, data, (size_t)len))
        return;
    if (f->type == T_RANDOM && len < f->reclen)
        set_pos(f, start + f->reclen);
}

/* sub_put2: in a RANDOM file a variable-length string goes after its length,
 * 2 bytes, or above 32767 bytes 8: the low 15 bits with bit 15 set, then the
 * rest of the length shifted down by 15 in the next 6 bytes. */
void qbrt_put_str(int32_t fileno, int64_t pos, qbrt_str *s, int32_t passed) {
    if (qbrt_new_error)
        return;
    File *f = getput_file(fileno, 1);
    if (!f)
        return;
    if (f->type == T_BINARY) {
        qbrt_put_bytes(fileno, pos, s->chr, s->len, passed);
        return;
    }
    uint64_t l = (uint64_t)s->len;
    int head = l > 32767 ? 8 : 2;
    unsigned char *buf = malloc((size_t)l + 8);
    if (!buf)
        abort();
    memset(buf, 0, 8);
    buf[0] = (unsigned char)(l & 255);
    buf[1] = (unsigned char)((l >> 8) & 127);
    if (head == 8) {
        buf[1] |= 128;
        for (int k = 0; k < 6; k++)
            buf[2 + k] = (unsigned char)((l >> 15) >> (8 * k));
    }
    if (l)
        memcpy(buf + head, s->chr, (size_t)l);
    qbrt_put_bytes(fileno, pos, buf, (int64_t)l + head, passed);
    free(buf);
}

/* sub_get2: a BINARY file fills the string's present length. A RANDOM file
 * reads the whole record (records shorter than 2 bytes are error 59): no
 * bytes give "" without a move, else the position moves to the next record
 * and the string is the length the header gives; a length beyond the record
 * is error 59 and the position goes back to the record's start. libqb then
 * takes the bytes from its record buffer even past the record's end (a
 * header of 8 bytes and a length near the record's); here those are zeros. */
void qbrt_get_str(int32_t fileno, int64_t pos, qbrt_str *dst, int32_t passed) {
    if (qbrt_new_error)
        return;
    File *f = getput_file(fileno, 0);
    if (!f)
        return;
    if (f->type == T_BINARY) {
        int32_t n = dst->len;
        char *buf = malloc((size_t)n + 1);
        if (!buf)
            abort();
        if (qbrt_get_bytes(fileno, pos, buf, n, passed))
            qbrt_str_set(dst, qbrt_str_lit(buf, n));
        free(buf);
        return;
    }
    if (f->reclen < 2) {
        qbrt_error(59);
        return;
    }
    if (passed) {
        pos--;
        if (pos < 0) {
            qbrt_error(63);
            return;
        }
        set_pos(f, pos * f->reclen);
    }
    int64_t start = f->pos;
    unsigned char *data = calloc((size_t)f->reclen + 8, 1);
    if (!data)
        abort();
    int64_t got = read_here(f, data, f->reclen);
    if (got <= 0) {
        if (got == 0)
            qbrt_str_set(dst, qbrt_str_lit("", 0));
        free(data);
        return;
    }
    set_pos(f, start + f->reclen);
    uint64_t l = (uint64_t)data[0] | (uint64_t)data[1] << 8;
    int x = 2;
    if (l & 32768) {
        if (f->reclen < 8) {
            set_pos(f, start);
            qbrt_error(59);
            free(data);
            return;
        }
        uint64_t w = 0;
        for (int k = 0; k < 8; k++)
            w |= (uint64_t)data[k] << (8 * k);
        l = (l & 0x7FFF) + ((w >> 16) << 15);
        x = 8;
    }
    if ((uint64_t)f->reclen < l) {
        set_pos(f, start);
        qbrt_error(59);
        free(data);
        return;
    }
    qbrt_str_set(dst, qbrt_str_lit((char *)data + x, (int32_t)l));
    free(data);
}

/* sub_seek: a record number in a RANDOM file, else a 1-based byte position;
 * either below 1 is error 63. Any mode may seek. */
void qbrt_seek(int32_t fileno, int64_t pos) {
    if (qbrt_new_error)
        return;
    File *f = file_get(fileno);
    if (!f) {
        qbrt_error(52);
        return;
    }
    if (f->type == T_RANDOM) {
        pos--;
        if (pos < 0) {
            qbrt_error(63);
            return;
        }
        pos = pos * f->reclen + 1;
    }
    pos--;
    if (pos < 0) {
        qbrt_error(63);
        return;
    }
    set_pos(f, pos);
}

/* func_seek: the next record number (RANDOM) or 1-based byte position */
int64_t qbrt_seek_pos(int32_t fileno) {
    File *f = file_get(fileno);
    if (!f) {
        qbrt_error(52);
        return 0;
    }
    if (f->type == T_RANDOM)
        return f->pos / f->reclen + 1;
    return f->pos + 1;
}

/* func_loc: the last record (RANDOM), the byte position (BINARY), or the
 * byte position divided by 128 (INPUT, OUTPUT, APPEND) */
int64_t qbrt_loc(int32_t fileno) {
    File *f = file_get(fileno);
    if (!f) {
        qbrt_error(52);
        return 0;
    }
    if (f->type == T_RANDOM)
        return f->pos / f->reclen;
    if (f->type == T_BINARY)
        return f->pos;
    return f->pos / 128;
}

/* func_input with a file number. A failed call still returns n bytes (libqb
 * returns its buffer, whose unread part is not defined; here it is zeros),
 * except after a negative n or a failed BINARY read. INPUT files read through
 * file_input_chr, so CHR$(26) ends them, and a short read is error 62; BINARY
 * files return what is left and set EOF. RANDOM, OUTPUT and APPEND files are
 * error 62, as in QB (input_dollar_binary, input_dollar_text, input_dollar_errors). */
qbrt_str *qbrt_input_file(int32_t n, int32_t fileno) {
    if (qbrt_new_error)
        return qbrt_str_lit("", 0);
    int32_t len = n < 0 ? 0 : n;
    char *buf = calloc((size_t)len + 1, 1);
    if (!buf)
        abort();
    File *f = file_get(fileno);
    if (!f)
        qbrt_error(52);
    else if (f->type != T_BINARY && f->type != T_INPUT)
        qbrt_error(62);
    else if (!f->can_read)
        qbrt_error(75);
    else if (n < 0)
        qbrt_error(52);
    else if (f->type == T_INPUT) {
        for (int32_t x = 0; x < n; x++) {
            int c = input_chr(f);
            if (c == -1)
                qbrt_error(62);
            if (c < 0)
                break;
            buf[x] = (char)c;
            if (!f->eof_passed) {
                input_chr(f);
                if (!f->eof_passed)
                    set_pos(f, f->pos - 1);
            }
        }
    } else if (n > 0) {
        long got = qbrt_plat_file_read(f->handle, f->pos, buf, (size_t)n);
        if (got < 0) {
            qbrt_error(75);
            len = 0;
        } else {
            f->pos += got;
            f->eof_passed = got < n;
            len = (int32_t)got;
        }
    }
    qbrt_str *r = qbrt_str_lit(buf, len);
    free(buf);
    return r;
}

/* ---- WRITE # and INPUT # (libqb: the code xfilewrite and xwrite generate,
 * file_input_skip1310(), file_input_nextitem(), n_inputnumberfromfile(),
 * sub_file_input_string(), func_file_input_float(), func_file_input_int64()) */

/* One WRITE item: a number is LTRIM$(STR$(x)), a string is in quotes (inner
 * quotes are not escaped); a comma follows unless it is the last item, which
 * ends the line. */
static qbrt_str *write_text(qbrt_str *item, int32_t is_str, int32_t last) {
    qbrt_str *quote = qbrt_str_lit("\"", 1);
    qbrt_str *r;
    if (is_str) {
        r = qbrt_str_add(qbrt_str_add(quote, item), qbrt_str_lit("\"", 1));
    } else {
        int32_t skip = 0;
        while (skip < item->len && item->chr[skip] == ' ')
            skip++;
        r = qbrt_str_lit(item->chr + skip, item->len - skip);
    }
    return last ? r : qbrt_str_add(r, qbrt_str_lit(",", 1));
}

void qbrt_file_write(int32_t fileno, qbrt_str *item, int32_t is_str, int32_t last) {
    qbrt_file_print(fileno, write_text(item, is_str, last), 0, 0, last);
}

void qbrt_write(qbrt_str *item, int32_t is_str, int32_t last) {
    if (qbrt_new_error)
        return;
    qbrt_print_raw(write_text(item, is_str, last), last);
}

/* file_input_skip1310: a CR or LF was just read; skip its LF or CR partner. */
static void input_skip1310(File *f, int c) {
    int next = input_chr(f);
    if (next < 0)
        return;
    if ((c == 10 && next != 13) || (c == 13 && next != 10)) {
        f->pos--;
    } else {
        next = input_chr(f);
        if (next < 0)
            return;
        f->pos--;
    }
}

/* file_input_nextitem: after an item, skip spaces up to and including the
 * next comma or line end. */
static void input_nextitem(File *f, int c) {
    for (;;) {
        if (c == -1)
            return;
        if (c == 32) {
            int next = input_chr(f);
            if (next < 0)
                return;
            if (next != 32 && next != 44 && next != 10 && next != 13) {
                f->pos--;
                return;
            }
            c = next;
            continue;
        }
        if (c == 44)
            return;
        if (c == 10 || c == 13) {
            input_skip1310(f, c);
            return;
        }
        c = input_chr(f);
        if (c == -2)
            return;
    }
}

/* The checks every INPUT # item makes first. */
static File *input_file(int32_t fileno) {
    File *f = file_get(fileno);
    if (!f) {
        qbrt_error(52);
        return NULL;
    }
    if (f->type != T_INPUT) {
        qbrt_error(54);
        return NULL;
    }
    if (!f->can_read) {
        qbrt_error(75);
        return NULL;
    }
    return f;
}

enum { NUM_OK = 0, NUM_OVERFLOW = 1, NUM_EOF = 2, NUM_FAILED = 3 };

/* n_inputnumberfromfile: the digits of the next item; text that is not a
 * number gives 0. */
static int input_number(File *f, Number *n) {
    int step = 0, c, exponent_digits = 0, negate_exponent = 0, ret = NUM_OVERFLOW;
    int64_t exponent_value = 0;

    memset(n, 0, sizeof *n);
    do {
        c = input_chr(f);
        if (c == -2)
            return NUM_FAILED;
        if (c == -1) {
            ret = NUM_EOF;
            goto error;
        }
    } while (c == 32);

    if (c == 38) { /* & */
        c = input_chr(f);
        if (c == -2)
            return NUM_FAILED;
        if (c == -1)
            goto got;
        int radix = 0;
        if (c == 'H' || c == 'h')
            radix = 1;
        else if (c == 'O' || c == 'o')
            radix = 2;
        else if (c == 'B' || c == 'b')
            radix = 3;
        if (!radix)
            goto got;
        for (;;) {
            c = input_chr(f);
            if (c == -2)
                return NUM_FAILED;
            int digit;
            if (radix == 1)
                digit = (c >= 48 && c <= 57) || (c >= 65 && c <= 70) || (c >= 97 && c <= 102);
            else if (radix == 2)
                digit = c >= 48 && c <= 55;
            else
                digit = c == 48 || c == 49;
            if (!digit)
                goto got;
            if (n->ndigits == 256)
                goto error;
            n->digit[n->ndigits++] = (uint8_t)c;
            n->radix = radix;
        }
    }

    for (;;) {
        if (c == -1)
            break;
        if (c == 45) { /* - */
            if (step == 0) {
                n->neg = 1;
                step = 1;
            } else if (step == 3) {
                negate_exponent = 1;
                step = 4;
            } else {
                break;
            }
        } else if (c == 43) { /* + */
            if (step == 0)
                step = 1;
            else if (step == 3)
                step = 4;
            else
                break;
        } else if (c >= 48 && c <= 57) {
            if (step <= 1) {
                step = 1;
                if (n->ndigits || c > 48) {
                    if (n->ndigits)
                        n->exp++;
                    if (n->ndigits == 256)
                        goto error;
                    n->digit[n->ndigits++] = (uint8_t)c;
                }
            }
            if (step == 2) {
                if (n->ndigits == 0 && c == 48)
                    n->exp--;
                if (n->ndigits || c > 48) {
                    if (n->ndigits == 256)
                        goto error;
                    n->digit[n->ndigits++] = (uint8_t)c;
                }
            }
            if (step >= 3) {
                step = 4;
                if (exponent_digits || c > 48) {
                    if (exponent_digits == 18)
                        goto error;
                    exponent_value = exponent_value * 10 + (c - 48);
                    exponent_digits++;
                }
            }
        } else if (c == 46) { /* . */
            if (step > 1)
                break;
            if (n->ndigits == 0)
                n->exp = -1;
            step = 2;
        } else if (c == 'D' || c == 'E' || c == 'F' || c == 'd' || c == 'e' || c == 'f') {
            if (step > 2)
                break;
            step = 3;
        } else {
            break;
        }
        c = input_chr(f);
        if (c == -2)
            return NUM_FAILED;
    }

got:
    n->exp += negate_exponent ? -exponent_value : exponent_value;
    if (n->ndigits == 0) {
        n->exp = 0;
        n->neg = 0;
    }
    input_nextitem(f, c);
    return NUM_OK;
error:
    input_nextitem(f, c);
    return ret;
}

static int input_number_checked(int32_t fileno, Number *n) {
    File *f = input_file(fileno);
    if (!f)
        return NUM_FAILED;
    int r = input_number(f, n);
    if (r == NUM_OVERFLOW)
        qbrt_error(6);
    else if (r == NUM_EOF)
        qbrt_error(62);
    return r;
}

long double qbrt_file_input_float(int32_t fileno, int32_t bits, int32_t flags) {
    int is_float = flags & 1, is_unsigned = flags & 2;
    Number n;
    long double v;
    if (qbrt_new_error)
        return 0;
    if (input_number_checked(fileno, &n) != NUM_OK)
        return 0;
    if (!qbrt_num_to_float(&n, &v)) {
        qbrt_error(6);
        return 0;
    }
    if (is_float) {
        if (bits < 64 && v > 3.402823466E+38) {
            qbrt_error(6);
            return 0;
        }
        return v;
    }
    if (v < -9.2233720368547758E+18 || v > 9.2233720368547758E+18) {
        qbrt_error(6);
        return 0;
    }
    int64_t value = qbrt_qbr(v);
    int64_t maxval = is_unsigned ? ((int64_t)1 << bits) - 1 : ((int64_t)1 << (bits - 1)) - 1;
    int64_t minval = is_unsigned ? 0 : -((int64_t)1 << (bits - 1));
    if (value > maxval || value < minval) {
        qbrt_error(6);
        return 0;
    }
    return (long double)value;
}

int64_t qbrt_file_input_int64(int32_t fileno) {
    Number n;
    int64_t v;
    if (qbrt_new_error)
        return 0;
    if (input_number_checked(fileno, &n) != NUM_OK)
        return 0;
    if (qbrt_num_to_int64(&n, &v))
        return v;
    qbrt_error(6);
    return 0;
}

uint64_t qbrt_file_input_uint64(int32_t fileno) {
    Number n;
    uint64_t v;
    if (qbrt_new_error)
        return 0;
    if (input_number_checked(fileno, &n) != NUM_OK)
        return 0;
    if (qbrt_num_to_uint64(&n, &v))
        return v;
    qbrt_error(6);
    return 0;
}

/* sub_file_input_string: leading spaces and tabs are skipped; an item that
 * starts with a quote ends at the closing quote, any other at a comma or
 * line end, without its trailing spaces and tabs. */
void qbrt_file_input_string(int32_t fileno, qbrt_str *dst) {
    if (qbrt_new_error)
        return;
    File *f = input_file(fileno);
    if (!f)
        return;
    int c;
    do {
        c = input_chr(f);
        if (c == -2)
            return;
        if (c == -1) {
            qbrt_str_set(dst, qbrt_str_lit("", 0));
            qbrt_error(62);
            return;
        }
    } while (c == 32 || c == 9);
    int quoted = 0;
    if (c == 34) {
        quoted = 1;
        c = input_chr(f);
    }
    size_t cap = 64, n = 0;
    char *buf = malloc(cap);
    if (!buf)
        abort();
    for (;;) {
        if (c == -2) {
            free(buf);
            return;
        }
        if (c == -1)
            break;
        if (quoted ? c == 34 : (c == 44 || c == 10 || c == 13))
            break;
        if (n == cap) {
            cap *= 2;
            buf = realloc(buf, cap);
            if (!buf)
                abort();
        }
        buf[n++] = (char)c;
        c = input_chr(f);
    }
    if (!quoted)
        while (n && (buf[n - 1] == 32 || buf[n - 1] == 9))
            n--;
    for (;;) {
        if (c == -2) {
            free(buf);
            return;
        }
        if (c == -1 || c == 44)
            break;
        if (c == 10 || c == 13) {
            input_skip1310(f, c);
            break;
        }
        c = input_chr(f);
    }
    qbrt_str_set(dst, qbrt_str_lit(buf, (int32_t)n));
    free(buf);
}

int32_t qbrt_eof(int32_t fileno) {
    File *f = file_get(fileno);
    if (!f) {
        qbrt_error(52);
        return 0;
    }
    if (f->eof_passed)
        return -1;
    if (f->type == T_INPUT && f->pos >= qbrt_plat_file_size(f->handle))
        return -1;
    return 0;
}

int64_t qbrt_lof(int32_t fileno) {
    File *f = file_get(fileno);
    if (!f) {
        qbrt_error(52);
        return 0;
    }
    int64_t size = qbrt_plat_file_size(f->handle);
    if (size < 0) {
        qbrt_error(75);
        return 0;
    }
    return size;
}

int32_t qbrt_freefile(void) {
    int32_t n = 1;
    while (file_get(n))
        n++;
    return n;
}

/* LOCK and UNLOCK (sub_lock, sub_unlock, gfs_lock, gfs_unlock): the range
 * checks of libqb and then nothing, as libqb does on every target but
 * Windows (GFS_C); a sequential file always locks whole, a RANDOM file's
 * records count in record lengths (conformance/lock_unlock) */
static void lock_range(int32_t fileno, int64_t start, int64_t end, int32_t passed) {
    File *f;
    if (qbrt_new_error)
        return;
    f = file_get(fileno);
    if (!f) {
        qbrt_error(52);
        return;
    }
    if (f->type > T_BINARY)
        passed = 0;
    if (passed & 1) {
        start--;
        if (start < 0) {
            qbrt_error(5);
            return;
        }
        if (f->type == T_RANDOM)
            start *= f->reclen;
    } else {
        start = -1;
    }
    if (passed & 2) {
        end--;
        if (end < 0) {
            qbrt_error(5);
            return;
        }
        if (f->type == T_RANDOM)
            end = end * f->reclen + f->reclen - 1;
    } else {
        end = start;
        if (f->type == T_RANDOM)
            end = start + f->reclen - 1;
        if (!(passed & 1))
            end = -1;
    }
    if (start < -1 || end < -1)
        qbrt_error(5);
}

void qbrt_lock(int32_t fileno, int64_t start, int64_t end, int32_t passed) { lock_range(fileno, start, end, passed); }

void qbrt_unlock(int32_t fileno, int64_t start, int64_t end, int32_t passed) { lock_range(fileno, start, end, passed); }

/* ---- FIELD (libqb file-fields.cpp) ----------------------------------------- */

/* The window of a RANDOM file's record buffer that a string mirrors. The
 * string keeps its link when the file closes; a later LSET or FIELD finds the
 * file gone or reopened (another id) and drops it. */
struct qbrt_field {
    int32_t fileno;
    int64_t fileid;
    int64_t size;
    int64_t offset;
};

static int field_failed = 1;
static int32_t field_fileno;
static int64_t field_total, field_max;

static unsigned char *field_buffer(File *f) {
    if (!f->fbuf) {
        f->fbuf = calloc(f->reclen > 0 ? (size_t)f->reclen : 1, 1);
        if (!f->fbuf)
            abort();
    }
    return f->fbuf;
}

/* The file of a link, or NULL when it is closed, reopened or not RANDOM */
static File *field_link_file(const struct qbrt_field *l) {
    File *f = file_get(l->fileno);
    return f && f->type == T_RANDOM && f->id == l->fileid ? f : NULL;
}

static void field_unlink(qbrt_str *s) {
    free(s->field);
    s->field = NULL;
}

/* field_update: every string of the file takes the size of its field and the
 * record buffer's bytes */
static void field_update(File *f) {
    unsigned char *buf = field_buffer(f);
    for (int i = 0; i < f->nfstr; i++) {
        qbrt_str *s = f->fstr[i];
        if (s->len != s->field->size) {
            if (s->len > s->field->size)
                s->len = (int32_t)s->field->size;
            else
                qbrt_str_set(s, qbrt_space((int32_t)s->field->size));
        }
        memmove(s->chr, buf + s->field->offset, (size_t)s->field->size);
    }
}

void qbrt_field_free(qbrt_str *s) {
    File *f = field_link_file(s->field);
    if (f)
        for (int i = 0; i < f->nfstr; i++)
            if (f->fstr[i] == s) {
                memmove(&f->fstr[i], &f->fstr[i + 1], (size_t)(f->nfstr - i - 1) * sizeof *f->fstr);
                f->nfstr--;
                break;
            }
    field_unlink(s);
}

/* file_get plus the errors of field_new and field_get: a negative number is
 * error 54 (the TCP/IP exclusion), a closed file 52, a file that is not
 * RANDOM 54 */
static File *field_file(int32_t fileno) {
    File *f;
    if (fileno < 0) {
        qbrt_error(54);
        return NULL;
    }
    f = file_get(fileno);
    if (!f) {
        qbrt_error(52);
        return NULL;
    }
    if (f->type != T_RANDOM) {
        qbrt_error(54);
        return NULL;
    }
    return f;
}

void qbrt_field_new(int32_t fileno) {
    File *f;
    field_failed = 1;
    if (qbrt_new_error)
        return;
    f = field_file(fileno);
    if (!f)
        return;
    field_fileno = fileno;
    field_total = 0;
    field_max = f->reclen;
    field_failed = 0;
}

void qbrt_field_add(qbrt_str *s, int64_t size) {
    File *f;
    if (field_failed)
        return;
    if (qbrt_new_error) {
        field_failed = 1;
        return;
    }
    if (size < 0) {
        qbrt_error(5);
        field_failed = 1;
        return;
    }
    if (field_total + size > field_max) {
        qbrt_error(50);
        field_failed = 1;
        return;
    }
    f = field_file(field_fileno);
    if (!f) {
        field_failed = 1;
        return;
    }
    if (s->field)
        qbrt_field_free(s);
    s->field = malloc(sizeof *s->field);
    if (!s->field)
        abort();
    s->field->fileno = field_fileno;
    s->field->fileid = f->id;
    s->field->size = size;
    s->field->offset = field_total;
    if (f->nfstr == f->cfstr) {
        f->cfstr = f->cfstr ? f->cfstr * 2 : 8;
        f->fstr = realloc(f->fstr, (size_t)f->cfstr * sizeof *f->fstr);
        if (!f->fstr)
            abort();
    }
    f->fstr[f->nfstr++] = s;
    field_update(f);
    field_total += size;
}

/* GET #n[, record] and PUT #n[, record] move the whole record through the
 * buffer; a record past the end reads as zeros (field_get, field_put) */
void qbrt_field_get(int32_t fileno, int64_t record, int32_t passed) {
    File *f;
    if (qbrt_new_error)
        return;
    f = field_file(fileno);
    if (!f)
        return;
    if (!f->can_read) {
        qbrt_error(75);
        return;
    }
    if (passed) {
        if (--record < 0) {
            qbrt_error(63);
            return;
        }
        set_pos(f, record * f->reclen);
    }
    if (read_here(f, field_buffer(f), f->reclen) < 0)
        return;
    field_update(f);
}

void qbrt_field_put(int32_t fileno, int64_t record, int32_t passed) {
    File *f;
    if (qbrt_new_error)
        return;
    f = field_file(fileno);
    if (!f)
        return;
    if (!f->can_write) {
        qbrt_error(75);
        return;
    }
    if (passed) {
        if (--record < 0) {
            qbrt_error(63);
            return;
        }
        set_pos(f, record * f->reclen);
    }
    write_bytes(f, field_buffer(f), (size_t)f->reclen);
}

/* sub_lset, sub_rset: the text goes into the string without changing its length,
 * padded with spaces or cut off; a FIELD string then writes through to the
 * record buffer (lrset_field) */
static void lrset_field(qbrt_str *s) {
    File *f = field_link_file(s->field);
    unsigned char *buf;
    if (!f) {
        field_unlink(s);
        return;
    }
    buf = field_buffer(f);
    if (s->field->size <= s->len) {
        memmove(buf + s->field->offset, s->chr, (size_t)s->field->size);
    } else {
        memmove(buf + s->field->offset, s->chr, (size_t)s->len);
        memset(buf + s->field->offset + s->len, 32, (size_t)(s->field->size - s->len));
    }
    field_update(f);
}

static void lrset_bytes(char *dst, int32_t n, qbrt_str *src, int right) {
    if (src->len >= n) {
        if (n)
            memcpy(dst, src->chr, (size_t)n);
        return;
    }
    if (right) {
        if (src->len)
            memcpy(dst + n - src->len, src->chr, (size_t)src->len);
        memset(dst, 32, (size_t)(n - src->len));
    } else {
        if (src->len)
            memcpy(dst, src->chr, (size_t)src->len);
        memset(dst + src->len, 32, (size_t)(n - src->len));
    }
}

void qbrt_lset(qbrt_str *dst, qbrt_str *src) {
    if (qbrt_new_error)
        return;
    lrset_bytes(dst->chr, dst->len, src, 0);
    if (dst->field)
        lrset_field(dst);
}

void qbrt_rset(qbrt_str *dst, qbrt_str *src) {
    if (qbrt_new_error)
        return;
    lrset_bytes(dst->chr, dst->len, src, 1);
    if (dst->field)
        lrset_field(dst);
}

void qbrt_lset_fix(char *buf, int32_t n, qbrt_str *src) {
    if (!qbrt_new_error)
        lrset_bytes(buf, n, src, 0);
}

void qbrt_rset_fix(char *buf, int32_t n, qbrt_str *src) {
    if (!qbrt_new_error)
        lrset_bytes(buf, n, src, 1);
}

/* ---- names and directories ------------------------------------------------- */

/* '*' and '?' wildcards (FS_IsPatternMatching) */
static int match(const char *pat, const char *s) {
    if (!*pat)
        return !*s;
    if (*pat == '*') {
        for (;;) {
            if (match(pat + 1, s))
                return 1;
            if (!*s)
                return 0;
            s++;
        }
    }
    if (!*s)
        return 0;
    if (*pat == '?' || *pat == *s)
        return match(pat + 1, s + 1);
    return 0;
}

/* Splits "dir/pattern" into a directory (with its '/', or "./") and a pattern. */
static void split_path(const char *spec, char **dir, char **pat) {
    const char *slash = strrchr(spec, '/');
    if (slash) {
        size_t n = (size_t)(slash - spec) + 1;
        *dir = malloc(n + 1);
        if (!*dir)
            abort();
        memcpy(*dir, spec, n);
        (*dir)[n] = 0;
        *pat = malloc(strlen(slash + 1) + 1);
        if (!*pat)
            abort();
        strcpy(*pat, slash + 1);
    } else {
        *dir = malloc(3);
        *pat = malloc(strlen(spec) + 1);
        if (!*dir || !*pat)
            abort();
        strcpy(*dir, "./");
        strcpy(*pat, spec);
    }
}

static char *join(const char *dir, const char *name) {
    char *p = malloc(strlen(dir) + strlen(name) + 1);
    if (!p)
        abort();
    strcpy(p, dir);
    strcat(p, name);
    return p;
}

void qbrt_kill(qbrt_str *spec) {
    if (qbrt_new_error)
        return;
    char *s = path_cstr(spec);
    char *dir, *pat;
    split_path(s, &dir, &pat);
    int found = 0, err = 0;
    void *d = qbrt_plat_dir_open(dir);
    if (d) {
        const char *e;
        while ((e = qbrt_plat_dir_next(d)) != NULL) {
            if (!match(pat, e))
                continue;
            char *p = join(dir, e);
            if (qbrt_plat_path_kind(p) == 1) {
                found = 1;
                int r = qbrt_plat_remove(p);
                if (r && !err)
                    err = r == QBRT_PE_NOT_FOUND ? 53 : r == QBRT_PE_ACCESS ? 75 : 64;
            }
            free(p);
        }
        qbrt_plat_dir_close(d);
    }
    if (!found)
        qbrt_error(53);
    else if (err)
        qbrt_error(err);
    free(s);
    free(dir);
    free(pat);
}

/* sub_name: rename(); ENOENT 53, EINVAL 64, EACCES 75, anything else 5
 * (conformance/name_stmt) */
void qbrt_name(qbrt_str *oldname, qbrt_str *newname) {
    if (qbrt_new_error)
        return;
    char *o = path_cstr(oldname), *n = path_cstr(newname);
    int r = qbrt_plat_rename(o, n);
    free(o);
    free(n);
    if (r)
        qbrt_error(r == QBRT_PE_NOT_FOUND ? 53 : r == QBRT_PE_INVALID ? 64 : r == QBRT_PE_ACCESS ? 75 : 5);
}

void qbrt_mkdir(qbrt_str *path) {
    if (qbrt_new_error)
        return;
    char *p = path_cstr(path);
    int r = qbrt_plat_mkdir(p);
    free(p);
    if (r == QBRT_PE_EXISTS)
        qbrt_error(75);
    else if (r)
        qbrt_error(76);
}

/* sub_rmdir: not empty is 75, any other failure 76 */
void qbrt_rmdir(qbrt_str *path) {
    if (qbrt_new_error)
        return;
    char *p = path_cstr(path);
    int r = qbrt_plat_rmdir(p);
    free(p);
    if (r == QBRT_PE_NOT_EMPTY)
        qbrt_error(75);
    else if (r)
        qbrt_error(76);
}

/* sub_chdir: any failure is 76 */
void qbrt_chdir(qbrt_str *path) {
    if (qbrt_new_error)
        return;
    char *p = path_cstr(path);
    int r = qbrt_plat_chdir(p);
    free(p);
    if (r)
        qbrt_error(76);
}

/* func__cwd: with a trailing '/' */
qbrt_str *qbrt_cwd(void) {
    if (qbrt_new_error)
        return qbrt_str_lit("", 0);
    size_t cap = 4096;
    for (;;) {
        char *buf = malloc(cap + 1);
        if (!buf)
            abort();
        if (qbrt_plat_getcwd(buf, cap) == 0) {
            size_t n = strlen(buf);
            if (n == 0 || buf[n - 1] != '/') {
                buf[n] = '/';
                buf[n + 1] = 0;
            }
            qbrt_str *r = qbrt_str_lit(buf, (int32_t)strlen(buf));
            free(buf);
            return r;
        }
        free(buf);
        if (cap >= ((size_t)1 << 20))
            break;
        cap <<= 1;
    }
    qbrt_error(51);
    return qbrt_str_lit("", 0);
}

/* sub__writefile: no error-pending check, as in libqb; 76 when the file cannot be opened */
void qbrt_writefile(qbrt_str *path, qbrt_str *contents) {
    char *p = path_cstr(path);
    int h = qbrt_plat_file_open(p, QBRT_FILE_WRITE | QBRT_FILE_CREATE | QBRT_FILE_TRUNCATE);
    free(p);
    if (h < 0) {
        qbrt_error(76);
        return;
    }
    if (contents->len && qbrt_plat_file_write(h, 0, contents->chr, (size_t)contents->len) != 0)
        qbrt_error(75);
    qbrt_plat_file_close(h);
}

int32_t qbrt_fileexists(qbrt_str *path) {
    char *p = path_cstr(path);
    int k = qbrt_plat_path_kind(p);
    free(p);
    return k == 1 ? -1 : 0;
}

int32_t qbrt_direxists(qbrt_str *path) {
    char *p = path_cstr(path);
    int k = qbrt_plat_path_kind(p);
    free(p);
    return k == 2 ? -1 : 0;
}

qbrt_str *qbrt_readfile(qbrt_str *path) {
    if (qbrt_new_error)
        return qbrt_str_lit("", 0);
    char *p = path_cstr(path);
    int h = qbrt_plat_file_open(p, QBRT_FILE_READ);
    free(p);
    if (h < 0) {
        qbrt_error(53);
        return qbrt_str_lit("", 0);
    }
    int64_t size = qbrt_plat_file_size(h);
    if (size < 0 || size > INT32_MAX) {
        qbrt_plat_file_close(h);
        qbrt_error(75);
        return qbrt_str_lit("", 0);
    }
    char *buf = malloc((size_t)size + 1);
    if (!buf)
        abort();
    long n = qbrt_plat_file_read(h, 0, buf, (size_t)size);
    qbrt_plat_file_close(h);
    qbrt_str *r = qbrt_str_lit(buf, n > 0 ? (int32_t)n : 0);
    free(buf);
    return r;
}

/* No network on this backend (ADR-0016) */
int32_t qbrt_openclient(qbrt_str *spec) {
    (void)spec;
    qbrt_unimplemented("_OPENCLIENT (no network on this backend)");
    return 0;
}

/* _FILES$: one matching entry per call; without an argument, the next one
 * of the current listing; "" when it is exhausted. Directories get a '/'. */
qbrt_str *qbrt_files(qbrt_str *spec, int32_t passed) {
    static void *dir_handle;
    static char *dir, *pat;
    if (qbrt_new_error)
        return qbrt_str_lit("", 0);
    if (passed) {
        char *s = spec->len ? path_cstr(spec) : NULL;
        if (!s) {
            s = malloc(2);
            if (!s)
                abort();
            strcpy(s, "*");
        }
        free(dir);
        free(pat);
        if (dir_handle)
            qbrt_plat_dir_close(dir_handle);
        if (qbrt_plat_path_kind(s) == 2) {
            size_t n = strlen(s);
            dir = malloc(n + 2);
            pat = malloc(2);
            if (!dir || !pat)
                abort();
            strcpy(dir, s);
            if (n && s[n - 1] != '/')
                strcat(dir, "/");
            strcpy(pat, "*");
        } else {
            split_path(s, &dir, &pat);
        }
        free(s);
        dir_handle = qbrt_plat_dir_open(dir);
    } else if (!dir) {
        qbrt_error(5);
        return qbrt_str_lit("", 0);
    }
    const char *e = NULL;
    if (dir_handle) {
        while ((e = qbrt_plat_dir_next(dir_handle)) != NULL)
            if (match(pat, e))
                break;
    }
    if (!e) {
        if (dir_handle)
            qbrt_plat_dir_close(dir_handle);
        dir_handle = NULL;
        free(dir);
        free(pat);
        dir = pat = NULL;
        return qbrt_str_lit("", 0);
    }
    char *p = join(dir, e);
    int is_dir = qbrt_plat_path_kind(p) == 2;
    free(p);
    qbrt_str *r = qbrt_str_lit(e, (int32_t)strlen(e));
    if (is_dir)
        r = qbrt_str_add(r, qbrt_str_lit("/", 1));
    return r;
}

/* ---- FILES, RESET, _FULLPATH$, _DIR$ ------------------------------------------ */

static qbrt_str *dup_str(const char *s) { return qbrt_str_lit(s, (int32_t)strlen(s)); }

/* FS_GetFQN: the real path, with a '/' after a directory; the path itself
 * when it cannot be resolved */
static char *fqn(const char *path) {
    char buf[4096];
    const char *r = qbrt_plat_realpath(path, buf, sizeof buf) == 0 ? buf : path;
    size_t n = strlen(r);
    char *out = malloc(n + 2);
    if (!out)
        abort();
    memcpy(out, r, n + 1);
    if (qbrt_plat_path_kind(out) == 2 && (!n || out[n - 1] != '/')) {
        out[n] = '/';
        out[n + 1] = 0;
    }
    return out;
}

/* func__fullpath: error 76 where nothing is, "" for "" */
qbrt_str *qbrt_fullpath(qbrt_str *spec) {
    if (qbrt_new_error || !spec->len)
        return qbrt_str_lit("", 0);
    char *s = path_cstr(spec);
    int kind = qbrt_plat_path_kind(s);
    if (kind != 1 && kind != 2) {
        free(s);
        qbrt_error(76);
        return qbrt_str_lit("", 0);
    }
    char *f = fqn(s);
    qbrt_str *r = dup_str(f);
    free(f);
    free(s);
    return r;
}

/* RESET closes every open file, as CLOSE does */
void qbrt_reset(void) { qbrt_close(0, 0); }

/* sub_files: the directory of the listing and a line of 12-column names (an
 * 8.3 layout, whatever the name: the '.' of a name under 12 characters moves
 * to column 9, so ".hidden" prints as 8 spaces and ".hid"), "<DIR> " or 6
 * spaces after each, run together on the console, then the free space
 * (conformance/files_errors, scripts/files-test.sh). A listing with nothing in
 * it is error 53 after the directory line. */
void qbrt_files_list(qbrt_str *spec, int32_t passed) {
    if (qbrt_new_error)
        return;
    char *fs = passed && spec->len ? path_cstr(spec) : NULL;
    if (!fs) {
        fs = malloc(3);
        if (!fs)
            abort();
        strcpy(fs, "./");
    }
    char *dir_part, *pat;
    char *directory;
    if (qbrt_plat_path_kind(fs) == 2) {
        directory = fqn(fs);
    } else {
        split_path(fs, &dir_part, &pat);
        directory = fqn(dir_part);
        free(dir_part);
        free(pat);
    }
    qbrt_print_raw(dup_str(directory), 1);
    /* FS_GetDirectoryEntryName: the entries, with "." and ".." first */
    char **names = NULL;
    int n = 0, cap = 0;
    const char *lit_pat = NULL;
    char *scan_dir = NULL, *scan_pat = NULL, *single = NULL;
    if (strchr(fs, '*') || strchr(fs, '?')) {
        split_path(fs, &scan_dir, &scan_pat);
    } else if (qbrt_plat_path_kind(fs) == 1) {
        const char *slash = strrchr(fs, '/');
        single = malloc(strlen(slash ? slash + 1 : fs) + 1);
        if (!single)
            abort();
        strcpy(single, slash ? slash + 1 : fs);
    } else {
        scan_dir = malloc(strlen(fs) + 1);
        scan_pat = malloc(2);
        if (!scan_dir || !scan_pat)
            abort();
        strcpy(scan_dir, fs);
        strcpy(scan_pat, "*");
    }
    (void)lit_pat;
    if (single) {
        names = malloc(sizeof *names);
        if (!names)
            abort();
        names[n++] = single;
    } else {
        void *d = qbrt_plat_dir_open(scan_dir);
        if (d) {
            static const char *const dots[] = {".", ".."};
            for (int i = 0; i < 2; i++) {
                if (!match(scan_pat, dots[i]))
                    continue;
                if (n == cap) {
                    cap = cap ? cap * 2 : 16;
                    names = realloc(names, (size_t)cap * sizeof *names);
                    if (!names)
                        abort();
                }
                names[n] = malloc(3);
                if (!names[n])
                    abort();
                strcpy(names[n++], dots[i]);
            }
            const char *e;
            while ((e = qbrt_plat_dir_next(d)) != NULL) {
                if (!match(scan_pat, e))
                    continue;
                if (n == cap) {
                    cap = cap ? cap * 2 : 16;
                    names = realloc(names, (size_t)cap * sizeof *names);
                    if (!names)
                        abort();
                }
                names[n] = malloc(strlen(e) + 1);
                if (!names[n])
                    abort();
                strcpy(names[n++], e);
            }
            qbrt_plat_dir_close(d);
        }
    }
    if (!n) {
        qbrt_error(53);
    } else {
        for (int i = 0; i < n; i++) {
            char row[4200];
            size_t len = strlen(names[i]);
            if (len > 4000)
                len = 4000;
            memcpy(row, names[i], len);
            if (len < 12) {
                memset(row + len, ' ', 12 - len);
                for (int k = 0; k < 12; k++)
                    if (row[k] == '.') {
                        if (k <= 8) {
                            memmove(row + 8, row + k, 4);
                            memset(row + k, ' ', (size_t)(8 - k));
                        }
                        break;
                    }
                len = 12;
            }
            char *p = join(directory, names[i]);
            int is_dir = qbrt_plat_path_kind(p) == 2;
            free(p);
            memcpy(row + len, is_dir ? "<DIR> " : "      ", 6);
            qbrt_print(qbrt_str_lit(row, (int32_t)len + 6));
        }
        if (qbrt_pos(0) > 1)
            qbrt_print_newline();
        char line[64];
        snprintf(line, sizeof line, " %llu Bytes free", (unsigned long long)qbrt_plat_free_space(directory));
        qbrt_print_raw(dup_str(line), 1);
    }
    for (int i = 0; i < n; i++)
        free(names[i]);
    free(names);
    free(scan_dir);
    free(scan_pat);
    free(directory);
    free(fs);
}

/* func__dir: qb64pe's known folders, on its Linux names under $HOME (Windows
 * asks the shell there; here its names under %USERPROFILE%), the folder
 * missing meaning $HOME, and the Desktop for any other name */
qbrt_str *qbrt_known_dir(qbrt_str *context) {
    static const struct {
        const char *names; /* '|' separated, upper case */
        const char *under; /* below $HOME, or NULL */
        const char *alt;
    } kinds[] = {
        {"TEXT|DOCUMENT|DOCUMENTS|MY DOCUMENTS", "Documents", NULL},
        {"MUSIC|AUDIO|SOUND|SOUNDS|MY MUSIC", "Music", NULL},
        {"PICTURE|PICTURES|IMAGE|IMAGES|MY PICTURES|DCIM|CAMERA|CAMERA ROLL|PHOTO|PHOTOS", "Pictures", NULL},
        {"MOVIE|MOVIES|VIDEO|VIDEOS|MY VIDEOS", "Videos", NULL},
        {"DOWNLOAD|DOWNLOADS", "Downloads", NULL},
        {"DESKTOP", "Desktop", NULL},
        {"APPDATA|APPLICATION DATA|PROGRAM DATA|DATA", ".config", NULL},
        {"LOCALAPPDATA|LOCAL APPLICATION DATA|LOCAL PROGRAM DATA|LOCAL DATA", ".local/share", NULL},
        {"PROGRAMDATA|COMMON PROGRAM DATA", ".local/share", NULL},
        {"USERFONT|USER FONT|USERFONTS|USER FONTS", ".local/share/fonts", ".fonts"},
        {"HOME|USER|PROFILE|USERPROFILE|USER PROFILE", NULL, NULL},
        {NULL, NULL, NULL}};
    static const struct {
        const char *names;
        const char *first, *second;
    } absolute[] = {{"PROGRAMFILES|PROGRAM FILES|PROGRAMFILESX86|PROGRAMFILES X86|PROGRAM FILES X86|PROGRAM FILES 86|"
                     "PROGRAM FILES (X86)|PROGRAMFILES (X86)|PROGRAM FILES(X86)|PROGRAMFILES(X86)",
                     "/opt", NULL},
                    {"TMP|TEMP|TEMP FILES", "/var/tmp", "/tmp"},
                    {"FONT|FONTS", "/usr/share/fonts", "/usr/local/share/fonts"},
                    {NULL, NULL, NULL}};
    char *c = cstr(context);
    for (char *p = c; *p; p++)
        if (*p >= 'a' && *p <= 'z')
            *p = (char)(*p - 32);
    const char *home = qbrt_plat_getenv("HOME");
    char path[4096] = "";
    int found = 0;
    for (int i = 0; kinds[i].names && !found; i++) {
        const char *s = kinds[i].names;
        while (*s && !found) {
            const char *e = strchr(s, '|');
            size_t n = e ? (size_t)(e - s) : strlen(s);
            if (strlen(c) == n && !strncmp(c, s, n))
                found = i + 1;
            s += n + (e ? 1 : 0);
        }
    }
    if (found) {
        const char *under = kinds[found - 1].under, *alt = kinds[found - 1].alt;
        if (under && home) {
            snprintf(path, sizeof path, "%s/%s", home, under);
            if (qbrt_plat_path_kind(path) != 2) {
                path[0] = 0;
                if (alt) {
                    snprintf(path, sizeof path, "%s/%s", home, alt);
                    if (qbrt_plat_path_kind(path) != 2)
                        path[0] = 0;
                }
            }
        } else if (!under && home) {
            snprintf(path, sizeof path, "%s", home);
        }
    } else {
        for (int i = 0; absolute[i].names && !found; i++) {
            const char *s = absolute[i].names;
            while (*s && !found) {
                const char *e = strchr(s, '|');
                size_t n = e ? (size_t)(e - s) : strlen(s);
                if (strlen(c) == n && !strncmp(c, s, n))
                    found = 1;
                s += n + (e ? 1 : 0);
            }
            if (found) {
                snprintf(path, sizeof path, "%s", absolute[i].first);
                if (qbrt_plat_path_kind(path) != 2 && absolute[i].second) {
                    snprintf(path, sizeof path, "%s", absolute[i].second);
                }
                if (qbrt_plat_path_kind(path) != 2)
                    path[0] = 0;
            }
        }
        if (!found && home) {
            snprintf(path, sizeof path, "%s/Desktop", home);
            if (qbrt_plat_path_kind(path) != 2)
                path[0] = 0;
        }
    }
    free(c);
    if (!path[0])
        snprintf(path, sizeof path, "%s", home ? home : "./");
    size_t n = strlen(path);
    if (!n || path[n - 1] != '/')
        strcat(path, "/");
    return dup_str(path);
}

/* ---- environment -------------------------------------------------------------- */

static qbrt_str *lit(const char *s) {
    return qbrt_str_lit(s ? s : "", s ? (int32_t)strlen(s) : 0);
}

static char start_dir[4096];

/* libqb.cpp main(): FS_SaveStartDirectory(), then the executable's directory
 * becomes current (conformance/startdir_exe.bas). */
void qbrt_enter_exe_dir(void) {
    if (qbrt_plat_getcwd(start_dir, sizeof start_dir - 1) != 0)
        strcpy(start_dir, "./");
    size_t n = strlen(start_dir);
    if (n && start_dir[n - 1] != '/') {
        start_dir[n] = '/';
        start_dir[n + 1] = 0;
    }
    const char *exe = qbrt_plat_argv(0);
    const char *slash = exe ? strrchr(exe, '/') : NULL;
    if (!slash)
        return;
    /* the root keeps its slash, a device's too ("romfs:/", docs/adr/1383-*.md) */
    size_t len = (size_t)(slash - exe);
    if (len == 0 || exe[len - 1] == ':')
        len++;
    char *dir = malloc(len + 1);
    if (!dir)
        return;
    memcpy(dir, exe, len);
    dir[len] = 0;
    qbrt_plat_chdir(dir);
    free(dir);
}

/* The directory the program started in, with a trailing '/'. */
qbrt_str *qbrt_startdir(void) {
    return lit(start_dir);
}

qbrt_str *qbrt_command(int32_t index, int32_t passed) {
    if (passed) {
        if (index < 0 || index >= qbrt_plat_argc())
            return lit("");
        return lit(qbrt_plat_argv(index));
    }
    qbrt_str *r = lit("");
    for (int i = 1; i < qbrt_plat_argc(); i++) {
        if (i > 1)
            r = qbrt_str_add(r, lit(" "));
        r = qbrt_str_add(r, lit(qbrt_plat_argv(i)));
    }
    return r;
}

/* func__commandcount (libqb/src/command.cpp): argc - 1. */
int32_t qbrt_commandcount(void) {
    return qbrt_plat_argc() - 1;
}

qbrt_str *qbrt_environ(qbrt_str *name) {
    char *n = cstr(name);
    qbrt_str *r = lit(qbrt_plat_getenv(n));
    free(n);
    return r;
}

/* sub_environ: "NAME=value" or "NAME value"; an empty value removes NAME. It acts while an error is
 * pending (conformance/error_skips_files). */
void qbrt_environ_set(qbrt_str *s) {
    char *buf = cstr(s);
    char *sep = buf + strcspn(buf, " =");
    if (!*sep) {
        free(buf);
        qbrt_error(5);
        return;
    }
    *sep = 0;
    if (sep == buf + s->len - 1)
        qbrt_plat_setenv(buf, NULL);
    else
        qbrt_plat_setenv(buf, sep + 1);
    free(buf);
}

/* [32BIT] only for a 32-bit native build. A wasm32 program (make TARGET=wasm)
 * or a Vita one (TARGET=vita, vita-linux) or a Wii U one (TARGET=wiiu-linux)
 * is translated by qbooster on its 64-bit host, where $IF 64BIT holds and
 * _OFFSET is 64 bits, so it reports [64BIT] as well (`environ`). */
qbrt_str *qbrt_os(void) {
#if defined(__wasm__) || defined(__vita__) || defined(__WIIU__)
    return lit("[LINUX][64BIT]");
#else
    return lit(sizeof(void *) == 8 ? "[LINUX][64BIT]" : "[LINUX][32BIT]");
#endif
}

/* sub_shell, sub_shell2 (_HIDE), func_shell and func__shellhide in libqb/src/shell.cpp,
 * the POSIX branch: the command runs through system(); SHELL "" and a bare SHELL do
 * nothing, SHELL _HIDE with no command is error 5. A target with no shell gives what
 * system() gives when it cannot start one, -1 (docs/adr/1343-*.md). conformance/shell_stmt. */
static int shell_run(qbrt_str *cmd, int *exit_status) {
    char *c = cstr(cmd);
    int raw = qbrt_plat_shell(c, exit_status);
    while (qbrt_plat_shell_pending(&raw, exit_status))
        qbrt_wait_ns(10000000u);
    free(c);
    return raw;
}

void qbrt_shell(qbrt_str *cmd, int32_t passed) {
    if (qbrt_new_error || !passed || !cmd->len)
        return;
    shell_run(cmd, NULL);
}

void qbrt_shell_hidden(qbrt_str *cmd, int32_t passed) {
    if (qbrt_new_error)
        return;
    if (!passed || !cmd->len) {
        qbrt_error(5);
        return;
    }
    shell_run(cmd, NULL);
}

/* sub_shell3 and sub_shell4 (SHELL _DONTWAIT, and with _HIDE in either order): the
 * command is started and the program goes on; with _HIDE a missing or empty command
 * is error 5 (libqb has no console to launch). */
void qbrt_shell_dontwait(qbrt_str *cmd, int32_t passed) {
    if (qbrt_new_error || !passed || !cmd->len)
        return;
    char *c = cstr(cmd);
    qbrt_plat_shell_nowait(c);
    free(c);
}

void qbrt_shell_dontwait_hidden(qbrt_str *cmd, int32_t passed) {
    if (qbrt_new_error)
        return;
    if (!passed || !cmd->len) {
        qbrt_error(5);
        return;
    }
    qbrt_shell_dontwait(cmd, passed);
}

int64_t qbrt_shell_func(qbrt_str *cmd) {
    if (qbrt_new_error)
        return 1;
    if (!cmd->len)
        return 0;
    int status = 0;
    int raw = shell_run(cmd, &status);
    return raw == -1 ? -1 : status;
}

int64_t qbrt_shellhide_func(qbrt_str *cmd) {
    if (qbrt_new_error)
        return 1;
    if (!cmd->len) {
        qbrt_error(5);
        return 1;
    }
    return shell_run(cmd, NULL);
}
