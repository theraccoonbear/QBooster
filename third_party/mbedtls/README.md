# Mbed TLS (vendored)

TLS for the Linux HTTP backend (`runtime/backends/http/qbrt_http_mbedtls.c`, `make HTTP=mbedtls`, [ADR-1505](../../docs/adr/1505-linux-https-with-vendored-mbed-tls.md)).

- Version: 3.6.8, the 3.6 long-term-support line.
- Source: https://github.com/Mbed-TLS/mbedtls/releases/download/mbedtls-3.6.8/mbedtls-3.6.8.tar.bz2
- SHA-256: `bc54b818e87f49c0b3281dd85d24adaede0e63b4e822e3fbd49c005a38b9595b`
- Licence: Apache-2.0 OR GPL-2.0-or-later, taken under Apache-2.0 (`LICENSE`; notices in `THIRD_PARTY_NOTICES.md`). Mbed TLS 3.6.8 has no NOTICE file.

What is here:

- `include/` and `library/*.h`: unmodified from the tarball.
- `library/*.c`: only the sources listed in `SOURCES.txt`, unmodified. They are the ones `qbrt_mbedtls_config.h` links.
- `qbrt_mbedtls_config.h`, `SOURCES.txt` and this file are QBooster's. The stock `include/mbedtls/mbedtls_config.h` is not read: the build passes `-DMBEDTLS_CONFIG_FILE='<qbrt_mbedtls_config.h>'`.

`scripts/vendor-mbedtls.sh` writes `include/`, `library/` and `LICENSE` from the tarball after checking its SHA-256; `scripts/vendor-mbedtls.sh --check` diffs them against the tarball. Nothing in this directory is edited by hand.

It is compiled with the project's flags (`-std=c99 -Wall -Wextra -ffp-contract=off -fwrapv`) and without warnings.
