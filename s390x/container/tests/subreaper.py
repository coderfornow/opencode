# Runs a command as a child subreaper that reaps orphans, like `podman run --init` would.
import ctypes, os, sys
ctypes.CDLL(None).prctl(36, 1, 0, 0, 0)  # PR_SET_CHILD_SUBREAPER
pid = os.fork()
if pid == 0:
    os.execvp(sys.argv[1], sys.argv[1:])
while True:
    reaped, status = os.wait()
    if reaped == pid:
        sys.exit(os.waitstatus_to_exitcode(status))
