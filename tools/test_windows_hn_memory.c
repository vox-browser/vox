/* Run under windows_runtime_guard with a fresh profile. The title check
 * prevents a navigation error or an empty startup window passing the test. */
#define wmain browser_smoke_main
#include "test_windows_browser.c"
#undef wmain
#include <psapi.h>

static ULONGLONG cpu_milliseconds(HANDLE process) {
  FILETIME created, exited, kernel, user;
  if (!GetProcessTimes(process, &created, &exited, &kernel, &user)) return 0;
  ULARGE_INTEGER k = {{kernel.dwLowDateTime, kernel.dwHighDateTime}};
  ULARGE_INTEGER u = {{user.dwLowDateTime, user.dwHighDateTime}};
  return (k.QuadPart + u.QuadPart) / 10000;
}

/* An animated page also shows whether per-frame allocations are collected:
 * pass its address and exact document title. */
int wmain(int argc, wchar_t **argv) {
  if (argc < 3 || argc > 6) {
    fputs("usage: hn-memory.exe BROWSER NEW_PROFILE_DIR [LOCAL_HTML_OR_URL [TITLE [SECONDS]]]\n", stderr);
    return 2;
  }
  wchar_t const *page = argc > 3 ? argv[3] : L"https://news.ycombinator.com/";
  wchar_t const *expected = argc > 4 ? argv[4] : L"Hacker News";
  /* A longer run shows whether memory levels off; it reports growth past the
   * one-minute limit instead of stopping there. */
  int const duration = argc > 5 ? _wtoi(argv[5]) : 60;
  if (duration <= 0) return 2;
  if (!CreateDirectoryW(argv[2], NULL) ||
      !SetEnvironmentVariableW(L"VOX_PROFILE_DIR", argv[2])) return 2;
  if (!wcsstr(page, L"://")) {
    wchar_t settings[32768];
    char const json[] = "{\"allow_any_site\":true}";
    if (swprintf(settings, 32768, L"%ls\\settings.json", argv[2]) < 0 ||
        !write_fixture(settings, json, sizeof json - 1)) return 2;
  }
  wchar_t command[32768];
  if (swprintf(command, 32768, L"\"%ls\" --enable-javascript \"%ls\"", argv[1],
               page) < 0)
    return 2;
  STARTUPINFOW startup = {0};
  startup.cb = sizeof startup;
  /* A GUI program receives no console streams unless they are passed on. */
  startup.dwFlags = STARTF_USESTDHANDLES;
  startup.hStdInput = GetStdHandle(STD_INPUT_HANDLE);
  startup.hStdOutput = GetStdHandle(STD_OUTPUT_HANDLE);
  startup.hStdError = GetStdHandle(STD_ERROR_HANDLE);
  PROCESS_INFORMATION child = {0};
  if (!CreateProcessW(argv[1], command, NULL, NULL, TRUE, CREATE_NO_WINDOW,
                      NULL, NULL, &startup, &child)) return 2;
  CloseHandle(child.hThread);
  browser_pid = child.dwProcessId;
  HANDLE process = child.hProcess;
  int result = 1;
  if (!wait_title_matching(process, expected, 1)) goto done;
  for (int seconds = 0; seconds <= duration; seconds += 10) {
    if (seconds && WaitForSingleObject(process, 10000) != WAIT_TIMEOUT) goto done;
    PROCESS_MEMORY_COUNTERS_EX memory = {0};
    wchar_t title[512];
    if (!GetWindowTextW(browser_window, title, 512) ||
        !document_title_matches(title, expected, 1) ||
        !GetProcessMemoryInfo(process, (PROCESS_MEMORY_COUNTERS *)&memory,
                              sizeof memory)) goto done;
    printf("pid=%lu seconds=%d working_set=%zu private_bytes=%zu peak_working_set=%zu cpu_ms=%llu\n",
           browser_pid, seconds, memory.WorkingSetSize, memory.PrivateUsage,
           memory.PeakWorkingSetSize, cpu_milliseconds(process));
    fflush(stdout);
    if (argc <= 5 && memory.PrivateUsage >= 1024ULL * 1024 * 1024) goto done;
  }
  DWORD code;
  if (PostMessageW(browser_window, WM_CLOSE, 0, 0) &&
      WaitForSingleObject(process, 120000) == WAIT_OBJECT_0 &&
      GetExitCodeProcess(process, &code) && !code) result = 0;
done:
  if (result) {
    DWORD exit_code = 0;
    GetExitCodeProcess(process, &exit_code);
    fprintf(stderr, "memory check failed, child exit=%lu\n", exit_code);
    if (exit_code == STILL_ACTIVE) TerminateProcess(process, 1);
  }
  CloseHandle(process);
  return result;
}
