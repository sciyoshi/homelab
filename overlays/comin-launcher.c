/*
 * Stable launcher for the Comin launchd daemon on macOS.
 *
 * Full Disk Access for an ad-hoc signed binary is tied to its code hash, so
 * every Comin store path change used to drop the grant. launchd runs this
 * launcher from a fixed path outside /nix/store; it spawns Comin as a child
 * (not exec), so macOS attributes Comin's file access to the launcher, the
 * responsible process. Grant Full Disk Access to the launcher once.
 *
 * Changing this file changes the installed binary and requires a new grant.
 */
#include <errno.h>
#include <signal.h>
#include <spawn.h>
#include <stdio.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

extern char **environ;

static volatile sig_atomic_t child = 0;

static void forward(int sig) {
  if (child > 0)
    kill(child, sig);
}

int main(int argc, char **argv) {
  if (argc < 2) {
    fprintf(stderr, "usage: %s program [args...]\n", argv[0]);
    return 64;
  }

  struct sigaction sa;
  memset(&sa, 0, sizeof(sa));
  sa.sa_handler = forward;
  sigemptyset(&sa.sa_mask);
  sigaction(SIGTERM, &sa, NULL);
  sigaction(SIGINT, &sa, NULL);
  sigaction(SIGHUP, &sa, NULL);

  pid_t pid;
  int err = posix_spawn(&pid, argv[1], NULL, NULL, &argv[1], environ);
  if (err != 0) {
    fprintf(stderr, "comin-launcher: cannot spawn %s: %s\n", argv[1],
            strerror(err));
    return 127;
  }
  child = pid;

  int status;
  while (waitpid(pid, &status, 0) < 0) {
    if (errno != EINTR) {
      perror("comin-launcher: waitpid");
      return 1;
    }
  }

  if (WIFSIGNALED(status))
    return 128 + WTERMSIG(status);
  return WEXITSTATUS(status);
}
