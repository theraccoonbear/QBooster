/* HTTP in the default build: none (platform.h section 5, docs/adr/1059-*.md). */
#include "../../platform.h"

int qbrt_plat_http_available(void) { return 0; }

int qbrt_plat_http_start(const qbrt_http_request *req) {
    (void)req;
    return -1;
}

int qbrt_plat_http_poll(int handle, int *result, long *status) {
    (void)handle;
    *result = 0;
    *status = 0;
    return 1;
}

void qbrt_plat_http_end(int handle) { (void)handle; }

const char *qbrt_plat_http_strerror(int result) {
    (void)result;
    return 0;
}
