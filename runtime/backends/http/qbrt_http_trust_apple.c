/*
 * Server trust on iOS (docs/adr/1521-*.md): the HTTP backend of qbrt_http_mbedtls.c has no file of
 * root certificates to read there, so the chain a server sent is handed to Security.framework,
 * which judges it against the system's roots, the dates, the key usage and the host name as it does
 * for any app, and returns whether it is trusted. Its policy is SecPolicyCreateSSL, the one
 * URLSession uses for a server; no revocation check is asked for beyond that policy's default, and
 * the evaluation is not allowed to fetch anything (a server must send its intermediates).
 * Nothing here reads the network or a file of its own, and nothing is cached: one call per HTTPS
 * transfer, on the transfer's own thread.
 */
#include <CoreFoundation/CoreFoundation.h>
#include <Security/Security.h>
#include <stdbool.h>
#include <stddef.h>

/* 1 if the chain der[0..n) (leaf first, each len[i] bytes of DER) is trusted for host, else 0. */
int qbrt_http_apple_trust(const unsigned char *const *der, const size_t *len, size_t n, const char *host) {
    int trusted = 0; /* set only by a successful SecTrustEvaluateWithError: every other path returns 0 */
    if (!host || !*host || n == 0)
        return 0;
    CFMutableArrayRef certs = CFArrayCreateMutable(NULL, (CFIndex)n, &kCFTypeArrayCallBacks);
    CFStringRef name = CFStringCreateWithCString(NULL, host, kCFStringEncodingUTF8);
    SecPolicyRef policy = name ? SecPolicyCreateSSL(true, name) : NULL;
    SecTrustRef trust = NULL;
    size_t i;
    for (i = 0; certs && i < n; i++) {
        CFDataRef data = CFDataCreate(NULL, der[i], (CFIndex)len[i]);
        SecCertificateRef cert = data ? SecCertificateCreateWithData(NULL, data) : NULL;
        if (data)
            CFRelease(data);
        if (!cert)
            break;
        CFArrayAppendValue(certs, cert);
        CFRelease(cert);
    }
    if (certs && policy && i == n && SecTrustCreateWithCertificates(certs, policy, &trust) == errSecSuccess) {
        CFErrorRef error = NULL;
        /* The evaluation is a blocking call into trustd that the transfer's deadline cannot interrupt:
         * with fetching allowed it may wait on the network for missing intermediates or other
         * external data (#571). The chain the server sent is judged as OpenSSL and Mbed TLS clients
         * judge it, with nothing fetched. */
        SecTrustSetNetworkFetchAllowed(trust, false);
        trusted = SecTrustEvaluateWithError(trust, &error) ? 1 : 0;
        if (error)
            CFRelease(error);
    }
    if (trust)
        CFRelease(trust);
    if (policy)
        CFRelease(policy);
    if (name)
        CFRelease(name);
    if (certs)
        CFRelease(certs);
    return trusted;
}
