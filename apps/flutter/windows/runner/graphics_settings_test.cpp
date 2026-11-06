#include "graphics_settings.h"

#include <cstdlib>
#include <iostream>
#include <string>

int main() {
  // Dedicated disposable key; never modify the real user's graphics settings.
  const auto key = std::wstring(L"Software\\QubeCord\\Tests\\Graphics-") +
                   std::to_wstring(GetCurrentProcessId()) + L"-" +
                   std::to_wstring(GetTickCount64());
  bool ok = true;
  const auto check = [&ok](bool value, const char* message) {
    if (!value) { std::cerr << message << std::endl; ok = false; }
  };
  check(qubecord::ReadHardwareAcceleration(key.c_str()), "Default must be enabled");
  qubecord::graphics_supported = false;
  check(!qubecord::SaveHardwareAcceleration(false, key.c_str()),
        "Stock engine must reject writes");
  qubecord::graphics_supported = true;
  check(qubecord::SaveHardwareAcceleration(false, key.c_str()), "Disable write failed");
  check(!qubecord::ReadHardwareAcceleration(key.c_str()), "Disable did not persist");
  qubecord::graphics_active = true;
  check(qubecord::graphics_active, "Saving must not change the running mode");
  check(qubecord::SaveHardwareAcceleration(true, key.c_str()), "Enable write failed");
  check(qubecord::ReadHardwareAcceleration(key.c_str()), "Enable did not persist");
  const auto cleanup = RegDeleteTreeW(HKEY_CURRENT_USER, key.c_str());
  check(cleanup == ERROR_SUCCESS, "Test key cleanup failed");
  return ok ? EXIT_SUCCESS : EXIT_FAILURE;
}
