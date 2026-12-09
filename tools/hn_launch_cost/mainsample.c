// Diagnostic only: samples the main thread's stack with wall-clock timestamps
// Writes PROBE_OUT (text) at exit or after PROBE_SECONDS.
#include <dlfcn.h>
#include <libproc.h>
#include <mach-o/dyld.h>
#include <mach/mach.h>
#include <mach/mach_time.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/proc_info.h>
#include <sys/time.h>
#include <unistd.h>

#define MAXF 64
#define MAXS 60000
typedef struct {
	uint64_t t;
	uint64_t cpu_us;
	uint32_t state;
	uint32_t n;
	uint64_t pc[MAXF];
} sample_t;

static sample_t *samples;
static volatile int nsamples;
static mach_port_t main_thread;
static volatile int stop_flag;
static uint64_t t0_mach;
static double t0_since_start_ms;
static uintptr_t stack_lo, stack_hi;
static pthread_mutex_t dump_lock = PTHREAD_MUTEX_INITIALIZER;
static int dumped;

static double mach_ms(uint64_t t) {
	static mach_timebase_info_data_t tb;
	if (!tb.denom) mach_timebase_info(&tb);
	return (double)(t - t0_mach) * tb.numer / tb.denom / 1e6;
}

static void dump(void) {
	pthread_mutex_lock(&dump_lock);
	if (dumped) {
		pthread_mutex_unlock(&dump_lock);
		return;
	}
	dumped = 1;
	stop_flag = 1;
	const char *path = getenv("PROBE_OUT");
	if (!path) path = "/tmp/mainsample.txt";
	char buf[1024];
	snprintf(buf, sizeof buf, "%s.%d", path, getpid());
	FILE *f = fopen(buf, "w");
	if (!f) {
		pthread_mutex_unlock(&dump_lock);
		return;
	}
	fprintf(f, "# t0_since_start_ms %.3f\n", t0_since_start_ms);
	uint32_t ni = _dyld_image_count();
	for (uint32_t i = 0; i < ni; i++) {
		fprintf(f, "I %lx %lx %s\n", (unsigned long)_dyld_get_image_header(i),
			(unsigned long)_dyld_get_image_vmaddr_slide(i), _dyld_get_image_name(i));
	}
	int n = nsamples;
	for (int i = 0; i < n; i++) {
		sample_t *s = &samples[i];
		fprintf(f, "S %.3f %llu %u", mach_ms(s->t) + t0_since_start_ms, (unsigned long long)s->cpu_us, s->state);
		for (uint32_t j = 0; j < s->n; j++) fprintf(f, " %llx", (unsigned long long)s->pc[j]);
		fputc('\n', f);
	}
	// Symbolize unique non-main-image pcs in process.
	for (int i = 0; i < n; i++) {
		sample_t *s = &samples[i];
		for (uint32_t j = 0; j < s->n; j++) {
			Dl_info info;
			uint64_t pc = s->pc[j];
			if (pc && dladdr((void *)pc, &info)) {
				if (info.dli_fbase == (void *)_dyld_get_image_header(0)) continue;
				fprintf(f, "D %llx %s %s+%lu\n", (unsigned long long)pc,
					info.dli_fname ? strrchr(info.dli_fname, '/') + 1 : "?",
					info.dli_sname ? info.dli_sname : "?",
					info.dli_saddr ? (unsigned long)(pc - (uint64_t)info.dli_saddr) : 0UL);
			}
		}
	}
	fclose(f);
	pthread_mutex_unlock(&dump_lock);
}

static void *sampler(void *arg) {
	(void)arg;
	double seconds = getenv("PROBE_SECONDS") ? atof(getenv("PROBE_SECONDS")) : 5;
	int interval = getenv("PROBE_INTERVAL_US") ? atoi(getenv("PROBE_INTERVAL_US")) : 200;
	while (!stop_flag && nsamples < MAXS) {
		sample_t *s = &samples[nsamples];
		thread_basic_info_data_t bi;
		mach_msg_type_number_t bc = THREAD_BASIC_INFO_COUNT;
		if (thread_info(main_thread, THREAD_BASIC_INFO, (thread_info_t)&bi, &bc) != KERN_SUCCESS) break;
		if (thread_suspend(main_thread) != KERN_SUCCESS) break;
		arm_thread_state64_t st;
		mach_msg_type_number_t cnt = ARM_THREAD_STATE64_COUNT;
		if (thread_get_state(main_thread, ARM_THREAD_STATE64, (thread_state_t)&st, &cnt) == KERN_SUCCESS) {
			s->t = mach_absolute_time();
			s->state = bi.run_state;
			s->cpu_us = (uint64_t)bi.user_time.seconds * 1000000 + bi.user_time.microseconds +
				(uint64_t)bi.system_time.seconds * 1000000 + bi.system_time.microseconds;
			uint64_t pc = (uint64_t)__darwin_arm_thread_state64_get_pc(st);
			uint64_t lr = (uint64_t)__darwin_arm_thread_state64_get_lr(st);
			uint64_t fp = (uint64_t)__darwin_arm_thread_state64_get_fp(st);
			uint32_t k = 0;
			s->pc[k++] = pc & 0x0000ffffffffffffULL;
			s->pc[k++] = lr & 0x0000ffffffffffffULL;
			while (fp >= stack_lo && fp + 16 <= stack_hi && (fp & 7) == 0 && k < MAXF) {
				uint64_t *fr = (uint64_t *)fp;
				uint64_t next = fr[0], ret = fr[1] & 0x0000ffffffffffffULL;
				if (!ret) break;
				s->pc[k++] = ret;
				if (next <= fp) break;
				fp = next;
			}
			s->n = k;
			nsamples++;
		}
		thread_resume(main_thread);
		if (mach_ms(mach_absolute_time()) > seconds * 1000) break;
		usleep(interval);
	}
	dump();
	return NULL;
}

__attribute__((constructor)) static void probe_init(void) {
	if (getenv("PROBE_SKIP")) return;
	main_thread = mach_thread_self();
	pthread_t self = pthread_self();
	stack_hi = (uintptr_t)pthread_get_stackaddr_np(self);
	stack_lo = stack_hi - pthread_get_stacksize_np(self);
	t0_mach = mach_absolute_time();
	struct proc_bsdinfo info;
	struct timeval now;
	gettimeofday(&now, NULL);
	if (proc_pidinfo(getpid(), PROC_PIDTBSDINFO, 0, &info, sizeof info) == sizeof info) {
		t0_since_start_ms = (now.tv_sec - (double)info.pbi_start_tvsec) * 1000 +
			(now.tv_usec - (double)info.pbi_start_tvusec) / 1000;
	}
	samples = calloc(MAXS, sizeof(sample_t));
	atexit(dump);
	pthread_t th;
	pthread_create(&th, NULL, sampler, NULL);
	pthread_detach(th);
}
