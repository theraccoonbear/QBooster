/* The process entry of a native Nintendo Switch homebrew app (make
 * TARGET=switch BACKEND=sdl2, docs/adr/1383-*.md), in place of
 * core/qbrt_entry.c, and the libnx queries of switch_host.h.
 *
 * An app launched from the homebrew menu has no launch folder a person
 * chose. The start directory (_STARTDIR$, where a program writes its own
 * files) is the app's directory on the SD card, sdmc:/switch/NAME, made when
 * it is missing, so settings and saves stay there across launches. The
 * program's directory (the current directory, as the executable's is on the
 * desktop) is the app's RomFS, the data files packed into the .nro, when it
 * has one; else the start directory. argv[0] names the app in that
 * directory; the arguments scripts/switch-app.sh baked in come next, then
 * any the launcher passed (nxlink).
 *
 * An app runs host-driven (docs/adr/1062-*.md), as an iOS app does: the
 * program on a thread with a 64 MiB stack, the host loop and every SDL call
 * (docs/adr/1222-*.md) on this, the main thread. QBRT_EXEC=straight runs
 * it straight through instead.
 *
 * The system suspends the app while the HOME menu is open or the console
 * sleeps; libnx's applet hook reports each change of focus, which the
 * backend gives the program as focus events (sdl2.c).
 *
 * NAME and the baked arguments come from the object scripts/switch-app.sh
 * compiles for each app (qbrt_switch_name, qbrt_switch_args). */
#include <switch.h>

#include "../../core/qbrt.h"
#include "../../platform.h"
#include "switch_host.h"

#include <stdio.h>
#include <string.h>

#define MAX_ARGS 64

extern const char qbrt_switch_name[];
extern const char *const qbrt_switch_args[];

static AppletHookCookie hook_cookie;
/* focus changes not yet read, oldest first: leaving for the HOME menu and
 * coming back can both arrive in one pump after a suspension */
static int focus_q[8], focus_n;

static void applet_hook(AppletHookType type, void *param) {
    int in;
    (void)param;
    if (type != AppletHookType_OnFocusState)
        return;
    in = appletGetFocusState() == AppletFocusState_InFocus;
    if (focus_n > 0 && focus_q[focus_n - 1] == in)
        return;
    if (focus_n == (int)(sizeof focus_q / sizeof *focus_q))
        focus_n--;
    focus_q[focus_n++] = in;
}

int qbrt_switch_handheld(void) {
    return appletGetOperationMode() == AppletOperationMode_Handheld;
}

int qbrt_switch_pad_connected(int index) {
    if (index < 0 || index > 7)
        return 0;
    if (index == 0 && hidGetNpadStyleSet(HidNpadIdType_Handheld) != 0)
        return 1;
    return hidGetNpadStyleSet((HidNpadIdType)(HidNpadIdType_No1 + index)) != 0;
}

int qbrt_switch_focus_changed(int *in_focus) {
    if (focus_n == 0)
        return 0;
    *in_focus = focus_q[0];
    memmove(focus_q, focus_q + 1, (size_t)(focus_n - 1) * sizeof *focus_q);
    focus_n--;
    return 1;
}

int main(int argc, char **argv) {
    static char start[512], self[600];
    static char *args[MAX_ARGS + 1];
    const char *mode;
    int n = 0, i;
    snprintf(start, sizeof start, "sdmc:/switch/%s", qbrt_switch_name);
    qbrt_plat_mkdir("sdmc:/switch");
    qbrt_plat_mkdir(start);
    qbrt_plat_chdir(start);
    if (R_SUCCEEDED(romfsInit()))
        snprintf(self, sizeof self, "romfs:/%s.nro", qbrt_switch_name);
    else
        snprintf(self, sizeof self, "%s/%s.nro", start, qbrt_switch_name);
    args[n++] = self;
    for (i = 0; qbrt_switch_args[i] && n < MAX_ARGS; i++)
        args[n++] = (char *)qbrt_switch_args[i];
    for (i = 1; i < argc && n < MAX_ARGS; i++)
        args[n++] = argv[i];
    args[n] = NULL;
    /* suspended at the HOME menu and in sleep, as libnx's default, but told
     * so (an applet, launched from the Album, cannot set it and keeps its mode) */
    appletSetFocusHandlingMode(AppletFocusHandlingMode_SuspendHomeSleepNotify);
    appletHook(&hook_cookie, applet_hook, NULL);

    mode = qbrt_plat_getenv("QBRT_EXEC");
    if (!mode || !*mode || !strcmp(mode, "host"))
        return qbrt_host_main(n, args);
    if (strcmp(mode, "straight")) {
        static const char msg[] = "qbrt: QBRT_EXEC must be straight or host\n";
        qbrt_plat_error_write(msg, sizeof msg - 1);
        return 2;
    }
    qbrt_plat_init(n, args);
    qbrt_enter_exe_dir();
    qbrt_program();
    qbrt_end(); /* falling off the end of the program is an implicit END */
    return 0;
}
