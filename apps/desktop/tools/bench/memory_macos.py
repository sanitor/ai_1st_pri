"""Sample only the specified app's offline demo. No saved settings or session access."""
import argparse
import csv
import ctypes as ct
from pathlib import Path
import subprocess
import sys
import time


class Usage(ct.Structure):
    # Darwin sys/resource.h, rusage_info_v0. resident_size excludes compressed pages.
    _fields_ = [("uuid", ct.c_uint8 * 16)] + [(name, ct.c_uint64) for name in (
        "user", "system", "idle_wakes", "interrupts", "pageins", "wired", "resident",
        "footprint", "start", "exit")]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path, help="Path to the macOS .app bundle")
    parser.add_argument("--seconds", type=int, default=60)
    args = parser.parse_args()
    if sys.platform != "darwin" or args.seconds < 1:
        parser.error("Requires macOS and a positive duration")
    lib = ct.CDLL("/usr/lib/libproc.dylib", use_errno=True)
    lib.proc_pid_rusage.argtypes = [ct.c_int, ct.c_int, ct.POINTER(Usage)]
    csv_out = csv.writer(sys.stdout)
    csv_out.writerow(["elapsed_s", "physical_footprint_mib", "resident_mib"])
    exe = args.app.resolve() / "Contents/MacOS/AI First Pri"
    with subprocess.Popen([exe, "--demo"], stdout=subprocess.DEVNULL) as proc:
        try:
            start = time.monotonic()
            for tick in range(1, args.seconds + 1):
                time.sleep(max(0, start + tick - time.monotonic()))
                if proc.poll() is not None:
                    raise RuntimeError("Demo exited before capture finished")
                stats = Usage()
                if lib.proc_pid_rusage(proc.pid, 0, ct.byref(stats)):
                    raise OSError(ct.get_errno(), "proc_pid_rusage")
                csv_out.writerow([round(time.monotonic() - start, 2), round(stats.footprint / 2**20, 2),
                                  round(stats.resident / 2**20, 2)])
                sys.stdout.flush()
        finally:
            if proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    proc.kill()


if __name__ == "__main__":
    main()
