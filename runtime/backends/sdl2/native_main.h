/* The entry the native console apps share (the Nintendo Switch's .nro,
 * docs/adr/1383-*.md, and the PS Vita's .vpk, docs/adr/1442-*.md): what each
 * platform's main() does apart from its own set-up. */
#ifndef QBRT_SDL2_NATIVE_MAIN_H
#define QBRT_SDL2_NATIVE_MAIN_H

/* The app's name and the arguments the packaging script baked in, written by
 * scripts/native-app-lib.sh into an object compiled for each app: the name is
 * the app's folder and file name, the arguments end with a null pointer. */
extern const char qbrt_app_name[];
extern const char *const qbrt_app_args[];

/* Makes start, a directory the caller has made, the current directory, which
 * is the program's _STARTDIR$, builds the program's
 * argument list (self as argv[0], then the baked arguments, then the
 * launcher's argv[1..]) and runs the program: host-driven with its program on
 * a thread of its own (docs/adr/1062-*.md) unless QBRT_EXEC=straight. self
 * names the app in the program's directory (qbrt_enter_exe_dir makes that
 * directory current). Returns the program's exit status. */
int qbrt_native_run(const char *start, const char *self, int argc, char **argv);

#endif
