"""Measure one live Windows overlay after run.py --lod auto --check has prepared the models."""
import argparse
import subprocess
from run import HERE, engine_path
from pathlib import Path
from windows.display_gpu import gpu_args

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
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--far", action="store_true", help="simulate a distant pointer")
    mode.add_argument("--alternate", action="store_true",
                        help="benchmark only: submit every second frame, still scan every frame")
    hit = parser.add_mutually_exclusive_group()
    hit.add_argument("--point-hit", action="store_true")
    hit.add_argument("--layered", action="store_true")
    hit.add_argument("--async-hit", action="store_true")
    parser.add_argument("--students", type=int, choices=(1,3,10,20), default=1)
    parser.add_argument("--save", help="save the study viewport after warmup")
    parser.add_argument("--driver",choices=("vulkan","d3d12"),default="vulkan")
    parser.add_argument("--gpu-index",type=int)
    parser.add_argument("--trace",type=Path,help="write frame timings to CSV instead of sampling Windows counters")
    parser.add_argument("--seconds",type=int,help="trace at 30 FPS for this long instead of sweeping 30/60/uncapped/30")
    parser.add_argument("--cycle",action="store_true",help="alternate between far, head and transparent corner every 2s")
    args = parser.parse_args()
    if args.driver == "d3d12" and args.async_hit:
        parser.error("Godot 4.5.1 D3D12 async readback failed on this machine. Use --point-hit.")
    if args.gpu_index is not None and args.gpu_index < 0:
        parser.error("GPU index must be nonnegative")
    if args.seconds is not None and (not args.trace or args.seconds < 1):
        parser.error("--seconds requires --trace and a positive duration")
    if args.cycle and (not args.trace or not (args.async_hit or args.point_hit) or args.far):
        parser.error("--cycle requires --trace and pointer sampling without --far")
    if args.layered and (args.alternate or args.far):
        parser.error("layered mode presents every frame regardless of pointer position")
    if args.alternate and (args.point_hit or args.async_hit):
        parser.error("--alternate requires polygon hit testing")
    command = [engine_path(), "--path", str(HERE), "--rendering-method", "mobile",
               "--rendering-driver", args.driver, "--audio-driver", "Dummy", "--resolution",
               "136x180", "--quit-after", "1000", "-s", "study.gd", "--", "--perspective",
               "--ssao", "--lod", "auto", "--blue", "--overlay", "--profile-overlay"]
    command[1:1] = gpu_args(command[0],args.gpu_index,args.driver)
    command.extend(["--students", str(args.students)])
    if args.save:
        command.extend(["--profile-save", str(Path(args.save).resolve())])
    if args.layered:
        command.append("--layered")
    if args.async_hit:
        command.append("--async-hit")
    if args.point_hit:
        command.append("--point-hit")
    if args.far:
        command.append("--far")
    if args.alternate:
        command.append("--alternate-submit")
    if args.trace:
        import numpy as np
        pos = command.index("--quit-after")
        del command[pos:pos+2]
        args.trace.parent.mkdir(parents=True,exist_ok=True)
        command.extend(["--trace",str(args.trace.resolve())])
        if args.seconds:
            command.extend(["--trace-seconds",str(args.seconds)])
        if args.cycle:
            command.append("--cycle")
        subprocess.run(command,check=True,timeout=(args.seconds or 22)+60)
        samples = np.loadtxt(args.trace,delimiter=",",skiprows=1,ndmin=2)
        for index in np.unique(samples[:,0]):
            group = samples[samples[:,0]==index]
            ms = group[:,2:]/1000
            dt = ms[:,0]
            print(f"cap={group[0,1]:.0f} n={len(dt)} fps={1000/dt.mean():.3f} over50ms={(dt>50).sum()}")
            print("ms: interval,process,draw,hit,after_hit,viewport_cpu,viewport_gpu")
            print("p50/p95/p99/max",np.percentile(ms,[50,95,99,100],axis=0).round(3))
        raise SystemExit(0)
    with subprocess.Popen(command, stdout=subprocess.PIPE, text=True, encoding="utf8") as proc:
        complete = False
        async_seen = False
        for line in proc.stdout:
            print(line, end="", flush=True)
            if line.startswith("PROFILE_PID "):
                pid = int(line.split()[1])
                subprocess.run(["powershell.exe", "-NoProfile", "-Command",
                                SAMPLE.replace("PROCESS_ID", str(pid))], check=True, timeout=15)
            complete |= line.startswith("REGION ")
            async_seen |= line.startswith("ASYNC ")
        if proc.wait() or not complete or (args.async_hit and not args.far and not async_seen):
            raise SystemExit("Incomplete overlay run")
