/* Runs a program whose ALSA default PCM is a `file` plugin writing to the FIFO
 * FIFO (scripts/sound-oracle.sh), and copies what the program writes there to
 * OUT at the pace of a real device: RATE frames a second of 8-byte frames
 * (stereo 32-bit float). ALSA's `null` slave never makes the device wait, so
 * an unpaced device thread runs ahead of real time and calls back far more
 * often than once per period, so a callback can land between the two
 * un-pauses of a multi-voice PLAY (#644); with the FIFO held at one page and
 * drained at the real rate, the device thread calls back once per period, as
 * it does on a card.
 *
 * Exits with the status of the program (128 + the signal it died of), 124 when
 * terminated while the program was still running (after killing it).
 *
 * usage: sound-pace FIFO OUT RATE -- PROGRAM [ARG...] */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static volatile sig_atomic_t child_pid;

static void on_term(int sig) {
    (void)sig;
    if (child_pid > 0)
        kill((pid_t)child_pid, SIGKILL);
    _exit(124);
}

static void add_ns(struct timespec *t, long long ns) {
    long long total = t->tv_nsec + ns;
    t->tv_sec += (time_t)(total / 1000000000LL);
    t->tv_nsec = (long)(total % 1000000000LL);
}

static int write_all(int fd, const char *b, ssize_t n) {
    while (n > 0) {
        ssize_t w = write(fd, b, (size_t)n);
        if (w < 0) {
            if (errno == EINTR)
                continue;
            return -1;
        }
        b += w;
        n -= w;
    }
    return 0;
}

int main(int argc, char **argv) {
    if (argc < 6 || strcmp(argv[4], "--") != 0) {
        fprintf(stderr, "usage: sound-pace FIFO OUT RATE -- PROGRAM [ARG...]\n");
        return 2;
    }
    const char *fifo = argv[1];
    long rate = strtol(argv[3], NULL, 10);
    if (rate <= 0) {
        fprintf(stderr, "sound-pace: bad rate %s\n", argv[3]);
        return 2;
    }
    unlink(fifo);
    if (mkfifo(fifo, 0600) != 0) {
        perror("sound-pace: mkfifo");
        return 2;
    }
    int in = open(fifo, O_RDONLY | O_NONBLOCK);
    int out = open(argv[2], O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (in < 0 || out < 0) {
        perror("sound-pace: open");
        return 2;
    }
    if (fcntl(in, F_SETPIPE_SZ, 4096) < 0) {
        perror("sound-pace: F_SETPIPE_SZ");
        return 2;
    }
    signal(SIGTERM, on_term);
    pid_t pid = fork();
    if (pid < 0) {
        perror("sound-pace: fork");
        return 2;
    }
    if (pid == 0) {
        signal(SIGTERM, SIG_DFL);
        close(in);
        close(out);
        execvp(argv[5], argv + 5);
        perror("sound-pace: exec");
        _exit(127);
    }
    child_pid = pid;

    char buf[4096];
    struct timespec deadline = {0, 0};
    long long bytes = 0;
    int status = 0, exited = 0;
    for (;;) {
        struct pollfd p = {in, POLLIN, 0};
        int r = poll(&p, 1, exited ? 0 : 10);
        ssize_t n = 0;
        if (r > 0 && (p.revents & POLLIN))
            n = read(in, buf, sizeof buf);
        if (n > 0) {
            if (write_all(out, buf, n) != 0) {
                perror("sound-pace: write");
                kill(pid, SIGKILL);
                return 2;
            }
            if (!bytes)
                clock_gettime(CLOCK_MONOTONIC, &deadline);
            bytes += n;
            add_ns(&deadline, (long long)n * 1000000000LL / ((long long)rate * 8));
            if (!exited)
                while (clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME, &deadline, NULL) == EINTR)
                    ;
            continue;
        }
        if (exited)
            break;
        if (waitpid(pid, &status, WNOHANG) == pid)
            exited = 1;
        else if (r > 0) {
            /* the writer has gone (POLLHUP) and the program has not: do not spin */
            struct timespec ms = {0, 1000000};
            nanosleep(&ms, NULL);
        }
    }
    child_pid = 0;
    close(in);
    close(out);
    unlink(fifo);
    if (WIFSIGNALED(status))
        return 128 + WTERMSIG(status);
    return WEXITSTATUS(status);
}
