#include <errno.h>
#include <launch.h>
#include <signal.h>
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

extern char **environ;

static int set_sleep_disabled(char value) {
    char option[] = {value, '\0'};
    char *arguments[] = {"/usr/bin/pmset", "-a", "disablesleep", option, NULL};
    pid_t child;
    int result = posix_spawn(&child, arguments[0], NULL, NULL, arguments, environ);
    if (result != 0) return 0;

    for (int attempt = 0; attempt < 100; attempt++) {
        int status;
        pid_t waited = waitpid(child, &status, WNOHANG);
        if (waited == child) return WIFEXITED(status) && WEXITSTATUS(status) == 0;
        if (waited == -1 && errno != EINTR) return 0;
        usleep(100000);
    }
    kill(child, SIGKILL);
    while (waitpid(child, NULL, 0) == -1 && errno == EINTR) {}
    return 0;
}

static void handle_client(int client, uid_t allowed_uid) {
    uid_t uid;
    gid_t gid;
    struct timeval timeout = {.tv_sec = 3, .tv_usec = 0};
    setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof(timeout));
    setsockopt(client, SOL_SOCKET, SO_SNDTIMEO, &timeout, sizeof(timeout));
    if (getpeereid(client, &uid, &gid) != 0 || uid != allowed_uid) return;

    char request;
    if (read(client, &request, 1) != 1) return;
    int valid = request == '0' || request == '1';
    const char *reply = valid && set_sleep_disabled(request) ? "1" : "0";
    (void)write(client, reply, 1);
}

int main(int argc, char **argv) {
    if (geteuid() != 0 || argc != 2) return 1;
    char *end = NULL;
    errno = 0;
    unsigned long parsed = strtoul(argv[1], &end, 10);
    if (errno != 0 || *argv[1] == '\0' || *end != '\0' || parsed == 0 || (uid_t)parsed != parsed) return 1;
    uid_t allowed_uid = (uid_t)parsed;
    signal(SIGPIPE, SIG_IGN);

    int *sockets = NULL;
    size_t count = 0;
    if (launch_activate_socket("Listener", &sockets, &count) != 0 || count != 1) return 1;
    int listener = sockets[0];
    free(sockets);
    for (;;) {
        int client = accept(listener, NULL, NULL);
        if (client < 0) {
            if (errno == EINTR) continue;
            return 1;
        }
        handle_client(client, allowed_uid);
        close(client);
    }
}
