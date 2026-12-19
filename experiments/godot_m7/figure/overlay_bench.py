"""Measure one live Windows overlay after run.py --lod auto --check has prepared the models."""
import argparse
import subprocess
from run import HERE, engine_path

SAMPLE = r"""
$ErrorActionPreference = 'Stop'
$id = PROCESS_ID
$p = Get-Process -Id $id
$cpu = $p.CPU
$threads = @{}
foreach ($t in $p.Threads) { $threads[$t.Id] = $t.TotalProcessorTime.TotalSeconds }
$clock = [Diagnostics.Stopwatch]::StartNew()
$readings = Get-Counter "\GPU Engine(pid_${id}_*)\Utilization Percentage" -SampleInterval 1 -MaxSamples 10
$p.Refresh()
$core = ($p.CPU - $cpu) * 100 / $clock.Elapsed.TotalSeconds
$elapsed = $clock.Elapsed.TotalSeconds
$hot = foreach ($t in $p.Threads) {
    if ($threads.ContainsKey($t.Id)) {
        [pscustomobject]@{Thread=$t.Id; CorePct=[math]::Round(100*($t.TotalProcessorTime.TotalSeconds-$threads[$t.Id])/$elapsed,2)}
    }
}
$hot | Sort-Object CorePct -Descending | Select-Object -First 4
$gpu = foreach ($sample in $readings) {
    ($sample.CounterSamples | Measure-Object -Property CookedValue -Maximum).Maximum
}
'CPU_one_core={0:F2}% working_set={1:F1}MiB private={2:F1}MiB GPU_busiest_engine={3:F2}%' -f $core,($p.WorkingSet64/1MB),($p.PrivateMemorySize64/1MB),($gpu | Measure-Object -Average).Average
"""

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--alternate", action="store_true",
                        help="benchmark only: submit every second frame, still scan every frame")
    args = parser.parse_args()
    command = [engine_path(), "--path", str(HERE), "--rendering-method", "mobile",
               "--rendering-driver", "vulkan", "--audio-driver", "Dummy", "--resolution",
               "136x180", "--quit-after", "1000", "-s", "study.gd", "--", "--perspective",
               "--ssao", "--lod", "auto", "--blue", "--overlay", "--profile-overlay"]
    if args.alternate:
        command.append("--alternate-submit")
    with subprocess.Popen(command, stdout=subprocess.PIPE, text=True, encoding="utf8") as proc:
        complete = False
        for line in proc.stdout:
            print(line, end="", flush=True)
            if line.startswith("PROFILE_PID "):
                pid = int(line.split()[1])
                subprocess.run(["powershell.exe", "-NoProfile", "-Command",
                                SAMPLE.replace("PROCESS_ID", str(pid))], check=True, timeout=15)
            complete |= line.startswith("REGION ")
        if proc.wait() or not complete:
            raise SystemExit("Incomplete overlay run")
