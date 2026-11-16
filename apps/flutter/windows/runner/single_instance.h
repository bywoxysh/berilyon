#ifndef RUNNER_SINGLE_INSTANCE_H_
#define RUNNER_SINGLE_INSTANCE_H_

#include <windows.h>

inline constexpr wchar_t kBerilyonWindowClass[] = L"Berilyon.Flutter.MainWindow";

// Keep the handle alive until the window and Flutter engine have shut down.
// Creating a named mutex is atomic, including during simultaneous launches.
class SingleInstance {
 public:
  SingleInstance() {
    handle_ = CreateMutexW(nullptr, FALSE, L"Local\\Berilyon.Flutter.SingleInstance");
    already_running_ = handle_ && GetLastError() == ERROR_ALREADY_EXISTS;
  }
  ~SingleInstance() {
    if (handle_) CloseHandle(handle_);
  }
  SingleInstance(const SingleInstance&) = delete;
  SingleInstance& operator=(const SingleInstance&) = delete;

  bool valid() const { return handle_ != nullptr; }
  bool already_running() const { return already_running_; }

  void ActivateExistingWindow() const {
    // The first process may still be starting and have no window yet.
    for (int attempt = 0; attempt < 100; ++attempt) {
      HWND window = FindWindowW(kBerilyonWindowClass, nullptr);
      if (window) {
        DWORD process_id = 0;
        GetWindowThreadProcessId(window, &process_id);
        AllowSetForegroundWindow(process_id);
        ShowWindowAsync(window, IsIconic(window) ? SW_RESTORE : SW_SHOW);
        SetForegroundWindow(window);
        return;
      }
      Sleep(50);
    }
  }

 private:
  HANDLE handle_ = nullptr;
  bool already_running_ = false;
};

#endif  // RUNNER_SINGLE_INSTANCE_H_
