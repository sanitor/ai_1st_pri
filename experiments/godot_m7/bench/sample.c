#include <libproc.h>
#include <mach/mach.h>
#include <mach/mach_time.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/resource.h>

int main(int argc, char **argv) {
  if (argc != 2)
    return 1;
  pid_t pid = atoi(argv[1]);
  struct proc_taskinfo task;
  struct rusage_info_v4 usage;
  if (proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &task, sizeof(task)) !=
          sizeof(task) ||
      proc_pid_rusage(pid, RUSAGE_INFO_V4, (rusage_info_t *)&usage))
    return 2;
  mach_port_t port;
  task_power_info_v2_data_t power;
  mach_msg_type_number_t size = TASK_POWER_INFO_V2_COUNT;
  long long gpu = -1;
  if (task_name_for_pid(mach_task_self(), pid, &port) == KERN_SUCCESS &&
      task_info(port, TASK_POWER_INFO_V2, (task_info_t)&power, &size) ==
          KERN_SUCCESS)
    gpu = power.gpu_energy.task_gpu_utilisation;
  mach_timebase_info_data_t clock;
  mach_timebase_info(&clock);
  unsigned long long cpu_ns =
      (task.pti_total_user + task.pti_total_system) * clock.numer / clock.denom;
  printf("%llu %llu %llu %llu %lld\n", cpu_ns, task.pti_resident_size,
         usage.ri_interrupt_wkups, usage.ri_pkg_idle_wkups, gpu);
}
