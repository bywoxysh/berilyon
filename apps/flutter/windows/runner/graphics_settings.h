#ifndef RUNNER_GRAPHICS_SETTINGS_H_
#define RUNNER_GRAPHICS_SETTINGS_H_

#include <windows.h>
#include <flutter/encodable_value.h>

namespace qubecord {
inline bool graphics_supported = false;
inline bool graphics_active = true;
constexpr wchar_t kGraphicsKey[] = L"Software\\QubeCord\\Graphics";

inline bool ReadHardwareAcceleration(const wchar_t* key = kGraphicsKey) {
  DWORD value = 1;
  DWORD size = sizeof(value);
  if (RegGetValueW(HKEY_CURRENT_USER, key, L"HardwareAcceleration",
                   RRF_RT_REG_DWORD, nullptr, &value, &size) != ERROR_SUCCESS) {
    return true;
  }
  return value != 0;
}

// Call before creating FlutterViewController. The stock engine ignores this
// private setting; expose the switch only when the patched DLL is present.
inline void InitializeGraphics() {
  using PatchVersion = int (*)();
  auto module = GetModuleHandleW(L"flutter_windows.dll");
  auto version = module ? reinterpret_cast<PatchVersion>(
      GetProcAddress(module, "QubeCordGraphicsPatchVersion")) : nullptr;
  graphics_supported = version && version() == 1;
  graphics_active = !graphics_supported || ReadHardwareAcceleration();
  SetEnvironmentVariableW(L"QUBECORD_SOFTWARE_RENDERING",
                          graphics_active ? L"0" : L"1");
}

inline flutter::EncodableMap GraphicsStatus() {
  using flutter::EncodableValue;
  return {{EncodableValue("supported"), EncodableValue(graphics_supported)},
          {EncodableValue("enabled"), EncodableValue(
              graphics_supported ? ReadHardwareAcceleration() : true)},
          {EncodableValue("active"), EncodableValue(graphics_active)}};
}

inline bool SaveHardwareAcceleration(bool enabled,
                                     const wchar_t* key = kGraphicsKey) {
  if (!graphics_supported) return false;
  const DWORD value = enabled ? 1 : 0;
  return RegSetKeyValueW(HKEY_CURRENT_USER, key,
                        L"HardwareAcceleration", REG_DWORD,
                        &value, sizeof(value)) == ERROR_SUCCESS;
}
}  // namespace qubecord
#endif
