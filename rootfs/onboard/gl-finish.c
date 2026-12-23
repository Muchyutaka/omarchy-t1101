/* Minimal LD_PRELOAD shim for Hyprland on T1101.
 *
 * On the display-only mediatek DRM node, Hyprland 0.57 misclassifies the Zink
 * software-EGL path as hardware rendering and calls glFlush instead of
 * glFinish before presenting. Partly rasterised frames reach the panel during
 * scrolling/animations (split or displaced regions). Calling the real glFinish
 * for Hyprland only guarantees the frame is complete before presentation.
 *
 * No Aquamarine symbols are interposed (0.16 is built with -Bsymbolic-functions).
 * Build: cc -O2 -fPIC -shared -Wall -Wextra gl-finish.c -ldl -o gl-finish.so
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>

extern char *program_invocation_short_name;

void glFlush(void) {
    typedef void (*gl_fn)(void);
    static gl_fn finish;
    static int selected = -1;
    if (!finish)
        finish = (gl_fn)dlsym(RTLD_NEXT, "glFinish");
    if (selected < 0) {
        const char *enabled = getenv("TABLET_FINISH_SOFTWARE_FRAMES");
        selected = enabled && !strcmp(enabled, "1") &&
                   program_invocation_short_name &&
                   !strcmp(program_invocation_short_name, "Hyprland");
    }
    if (selected && finish)
        finish();
    else {
        static gl_fn flush;
        if (!flush)
            flush = (gl_fn)dlsym(RTLD_NEXT, "glFlush");
        if (flush)
            flush();
    }
}
