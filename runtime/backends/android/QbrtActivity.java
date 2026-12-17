/* The activity of a program built by scripts/android-build.sh
 * (docs/adr/1072-*.md): SDL's SDLActivity, which runs SDL_main
 * (runtime/backends/android/qbrt_android.c) from libmain.so, with two
 * changes:
 *   - in a debuggable build, the launching intent's string arrays "args" and
 *     "env" (NAME=VALUE) become the program's arguments and environment, so
 *     tests can start it as a desktop test starts the executable
 *     (am start --esa args A,B --esa env NAME=VALUE);
 *   - the process ends with the activity, so a program started again starts
 *     in a new process with the runtime's state fresh. */
package qbrt.android;

import android.content.pm.ApplicationInfo;
import android.os.Bundle;
import android.system.ErrnoException;
import android.system.Os;

import org.libsdl.app.SDLActivity;

public class QbrtActivity extends SDLActivity {
    private boolean debuggable() {
        return (getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) != 0;
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        String[] env = debuggable() ? getIntent().getStringArrayExtra("env") : null;
        if (env != null) {
            for (String e : env) {
                int i = e.indexOf('=');
                if (i <= 0)
                    continue;
                try {
                    Os.setenv(e.substring(0, i), e.substring(i + 1), true);
                } catch (ErrnoException x) {
                    // the variable stays unset, as when it was not asked for
                }
            }
        }
        super.onCreate(savedInstanceState);
    }

    @Override
    protected String[] getArguments() {
        String[] args = debuggable() ? getIntent().getStringArrayExtra("args") : null;
        return args != null ? args : new String[0];
    }

    @Override
    protected void onDestroy() {
        super.onDestroy();
        if (isFinishing())
            System.exit(0);
    }
}
