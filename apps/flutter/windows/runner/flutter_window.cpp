#include "../audio/noise_channel.h"
#include "flutter_window.h"

#include <optional>
#include <cwchar>

#include "flutter/generated_plugin_registrant.h"
#include "resource.h"
#include "system_audio_devices.h"

namespace {
constexpr UINT kTrayMessage = WM_APP + 1;
constexpr UINT kTrayOpen = 1;
constexpr UINT kTrayExit = 2;
constexpr UINT kTrayMute = 3;
constexpr UINT kTrayDeafen = 4;
constexpr UINT kTrayVoiceSettings = 5;
constexpr UINT kTrayCheckUpdates = 6;
constexpr UINT kTrayThanks = 7;

enum class PreferredAppMode {
  Default,
  AllowDark,
  ForceDark,
  ForceLight,
  Max
};

using SetPreferredAppMode_t = PreferredAppMode(WINAPI*)(PreferredAppMode);
using AllowDarkModeForWindow_t = BOOL(WINAPI*)(HWND, BOOL);
using FlushMenuThemes_t = VOID(WINAPI*)();

void ConfigureDarkMode(HWND hwnd) {
  HMODULE uxtheme = LoadLibraryExW(L"uxtheme.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
  if (!uxtheme) {
    return;
  }
  auto set_preferred_mode = reinterpret_cast<SetPreferredAppMode_t>(
      GetProcAddress(uxtheme, MAKEINTRESOURCEA(135)));
  auto allow_dark_window = reinterpret_cast<AllowDarkModeForWindow_t>(
      GetProcAddress(uxtheme, MAKEINTRESOURCEA(133)));
  auto flush_menu_themes = reinterpret_cast<FlushMenuThemes_t>(
      GetProcAddress(uxtheme, MAKEINTRESOURCEA(136)));

  if (set_preferred_mode) {
    set_preferred_mode(PreferredAppMode::AllowDark);
  }
  if (allow_dark_window && hwnd) {
    allow_dark_window(hwnd, TRUE);
  }
  if (flush_menu_themes) {
    flush_menu_themes();
  }
  FreeLibrary(uxtheme);
}
}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  ConfigureDarkMode(GetHandle());

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  noise_channel_ = CreateNoiseChannel(flutter_controller_->engine()->messenger());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  taskbar_created_message_ = RegisterWindowMessageW(L"TaskbarCreated");
  AddTrayIcon();

  tray_channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(),
      "qubecord/tray",
      &flutter::StandardMethodCodec::GetInstance());

  tray_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        if (call.method_name() == "setAudioState") {
          const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
          if (args) {
            auto it_muted = args->find(flutter::EncodableValue("muted"));
            if (it_muted != args->end() && std::holds_alternative<bool>(it_muted->second)) {
              is_muted_ = std::get<bool>(it_muted->second);
            }
            auto it_deafened = args->find(flutter::EncodableValue("deafened"));
            if (it_deafened != args->end() && std::holds_alternative<bool>(it_deafened->second)) {
              is_deafened_ = std::get<bool>(it_deafened->second);
            }
          }
          result->Success();
        } else {
          result->NotImplemented();
        }
      });

  window_channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(),
      "qubecord/window",
      &flutter::StandardMethodCodec::GetInstance());

  window_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        if (call.method_name() == "getDefaultAudioDevices") {
          result->Success(flutter::EncodableValue(GetSystemAudioDevices()));
        } else if (call.method_name() == "setCustomFrame") {
          const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
          bool enable = false;
          if (args) {
            auto it = args->find(flutter::EncodableValue("enabled"));
            if (it != args->end() && std::holds_alternative<bool>(it->second)) {
              enable = std::get<bool>(it->second);
            }
          }
          SetCustomFrame(enable);
          result->Success();
        } else if (call.method_name() == "minimize") {
          ShowWindow(GetHandle(), SW_MINIMIZE);
          result->Success();
        } else if (call.method_name() == "toggleMaximize") {
          ShowWindow(GetHandle(), IsZoomed(GetHandle()) ? SW_RESTORE : SW_MAXIMIZE);
          result->Success();
        } else if (call.method_name() == "isMaximized") {
          result->Success(flutter::EncodableValue(IsZoomed(GetHandle()) != FALSE));
        } else if (call.method_name() == "closeWindow") {
          PostMessageW(GetHandle(), WM_CLOSE, 0, 0);
          result->Success();
        } else if (call.method_name() == "startDrag") {
          ReleaseCapture();
          SendMessageW(GetHandle(), WM_NCLBUTTONDOWN, HTCAPTION, 0);
          result->Success();
        } else if (call.method_name() == "setFullScreen") {
          const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
          bool enable = false;
          if (args) {
            auto it = args->find(flutter::EncodableValue("enabled"));
            if (it != args->end() && std::holds_alternative<bool>(it->second)) {
              enable = std::get<bool>(it->second);
            }
          }
          SetFullScreen(enable);
          result->Success();
        } else {
          result->NotImplemented();
        }
      });

  return true;
}

// Pencereyi başlık çubuğu ve kenarlıksız, bulunduğu monitörü kaplayacak şekilde
// tam ekrana alır; kapatınca önceki konum ve boyuta döner.
void FlutterWindow::SetFullScreen(bool enable) {
  HWND hwnd = GetHandle();
  if (!hwnd || enable == fullscreen_) {
    return;
  }
  if (enable) {
    saved_placement_.length = sizeof(saved_placement_);
    GetWindowPlacement(hwnd, &saved_placement_);
    saved_style_ = GetWindowLongPtr(hwnd, GWL_STYLE);
    MONITORINFO info{};
    info.cbSize = sizeof(info);
    if (GetMonitorInfo(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST), &info)) {
      SetWindowLongPtr(hwnd, GWL_STYLE, saved_style_ & ~WS_OVERLAPPEDWINDOW);
      SetWindowPos(hwnd, HWND_TOP, info.rcMonitor.left, info.rcMonitor.top,
                   info.rcMonitor.right - info.rcMonitor.left,
                   info.rcMonitor.bottom - info.rcMonitor.top,
                   SWP_NOOWNERZORDER | SWP_FRAMECHANGED);
      fullscreen_ = true;
    }
  } else {
    SetWindowLongPtr(hwnd, GWL_STYLE, saved_style_);
    SetWindowPlacement(hwnd, &saved_placement_);
    SetWindowPos(hwnd, nullptr, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOOWNERZORDER |
                     SWP_FRAMECHANGED);
    fullscreen_ = false;
  }
}

// Özel başlık çubuğu: pencerenin kendi başlık şeridini kaldırır, içeriği en üste
// çıkarır. Yan ve alt kenarlıklar (boyutlandırma) ve Windows'un yan yana
// dizme/gölge davranışı olduğu gibi kalır; simgeleri ve sürüklemeyi Dart çizer.
void FlutterWindow::SetCustomFrame(bool enable) {
  HWND hwnd = GetHandle();
  if (!hwnd || enable == custom_frame_) {
    return;
  }
  custom_frame_ = enable;
  SetWindowPos(hwnd, nullptr, 0, 0, 0, 0,
               SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOOWNERZORDER |
                   SWP_NOACTIVATE | SWP_FRAMECHANGED);
}

void FlutterWindow::OnDestroy() {
  window_channel_.reset();
  noise_channel_.reset();
  RemoveTrayIcon();
  if (tray_channel_) {
    tray_channel_ = nullptr;
  }
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

bool FlutterWindow::AddTrayIcon() {
  if (tray_icon_added_) {
    return true;
  }
  tray_icon_ = {};
  tray_icon_.cbSize = sizeof(tray_icon_);
  tray_icon_.hWnd = GetHandle();
  tray_icon_.uID = 1;
  tray_icon_.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP | NIF_SHOWTIP;
  tray_icon_.uCallbackMessage = kTrayMessage;
  tray_icon_.hIcon = LoadIconW(GetModuleHandleW(nullptr),
                              MAKEINTRESOURCEW(IDI_APP_ICON));
  wcscpy_s(tray_icon_.szTip, L"QubeCord");
  tray_icon_added_ = Shell_NotifyIconW(NIM_ADD, &tray_icon_) != FALSE;
  if (tray_icon_added_) {
    tray_icon_.uVersion = NOTIFYICON_VERSION_4;
    Shell_NotifyIconW(NIM_SETVERSION, &tray_icon_);
  }
  return tray_icon_added_;
}

void FlutterWindow::RemoveTrayIcon() {
  if (tray_icon_added_) {
    Shell_NotifyIconW(NIM_DELETE, &tray_icon_);
    tray_icon_added_ = false;
  }
}

void FlutterWindow::RestoreFromTray() {
  // Preserve a maximized window when it was hidden with the close button.
  ShowWindow(GetHandle(), IsIconic(GetHandle()) ? SW_RESTORE : SW_SHOW);
  SetForegroundWindow(GetHandle());
}

void FlutterWindow::ShowTrayMenu() {
  if (is_showing_tray_menu_) {
    return;
  }
  is_showing_tray_menu_ = true;

  HMENU menu = CreatePopupMenu();
  if (!menu) {
    is_showing_tray_menu_ = false;
    return;
  }

  // Header matching Discord styling
  AppendMenuW(menu, MF_STRING | MF_DISABLED | MF_GRAYED, 0, L"QubeCord");
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);

  AppendMenuW(menu, (is_muted_ ? MF_CHECKED : MF_UNCHECKED) | MF_STRING, kTrayMute, L"Sustur");
  AppendMenuW(menu, (is_deafened_ ? MF_CHECKED : MF_UNCHECKED) | MF_STRING, kTrayDeafen, L"Sa\u011f\u0131rla\u015ft\u0131r");
  AppendMenuW(menu, MF_STRING, kTrayVoiceSettings, L"Ses ve Video Ayarlar\u0131");
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(menu, MF_STRING, kTrayCheckUpdates, L"G\u00fcncellemeleri Denetle...");
  AppendMenuW(menu, MF_STRING, kTrayThanks, L"Te\u015fekk\u00fcrler");
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(menu, MF_STRING, kTrayOpen, L"QubeCord'u a\u00e7");
  AppendMenuW(menu, MF_STRING, kTrayExit, L"QubeCord'dan \u00c7\u0131k");
  SetMenuDefaultItem(menu, kTrayOpen, FALSE);

  POINT cursor{};
  GetCursorPos(&cursor);

  ConfigureDarkMode(GetHandle());
  SetForegroundWindow(GetHandle());

  const UINT command = TrackPopupMenu(
      menu,
      TPM_BOTTOMALIGN | TPM_LEFTALIGN | TPM_RIGHTBUTTON | TPM_RETURNCMD,
      cursor.x, cursor.y, 0,
      GetHandle(), nullptr);

  DestroyMenu(menu);

  PostMessageW(GetHandle(), WM_NULL, 0, 0);
  is_showing_tray_menu_ = false;
  if (command == kTrayExit) {
    // Explicit exit bypasses the close-to-tray handler.
    Destroy();
  } else if (command == kTrayOpen) {
    RestoreFromTray();
  } else if (command == kTrayMute) {
    is_muted_ = !is_muted_;
    if (tray_channel_) {
      tray_channel_->InvokeMethod("toggleMute", nullptr);
    }
  } else if (command == kTrayDeafen) {
    is_deafened_ = !is_deafened_;
    if (tray_channel_) {
      tray_channel_->InvokeMethod("toggleDeafen", nullptr);
    }
  } else if (command == kTrayVoiceSettings) {
    RestoreFromTray();
    if (tray_channel_) {
      tray_channel_->InvokeMethod("openVoiceSettings", nullptr);
    }
  } else if (command == kTrayCheckUpdates) {
    RestoreFromTray();
    if (tray_channel_) {
      tray_channel_->InvokeMethod("checkUpdates", nullptr);
    }
  } else if (command == kTrayThanks) {
    RestoreFromTray();
    if (tray_channel_) {
      tray_channel_->InvokeMethod("openThanks", nullptr);
    }
  } else {
    Shell_NotifyIconW(NIM_SETFOCUS, &tray_icon_);
  }
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (taskbar_created_message_ != 0 && message == taskbar_created_message_) {
    // Explorer restart removes all notification icons. Re-register ours and
    // reveal the window if the shell cannot provide a way to reopen it.
    tray_icon_added_ = false;
    if (!AddTrayIcon()) {
      RestoreFromTray();
    }
    return 0;
  }
  if (message == WM_NCCALCSIZE && custom_frame_ && wparam == TRUE && !fullscreen_) {
    auto* params = reinterpret_cast<NCCALCSIZE_PARAMS*>(lparam);
    const LONG original_top = params->rgrc[0].top;
    const LRESULT res = DefWindowProcW(hwnd, message, wparam, lparam);
    if (res != 0) {
      return res;
    }
    if (IsZoomed(hwnd)) {
      // Büyütülmüş pencere ekran dışına taşan çerçeve kadar içeride başlar.
      const UINT dpi = GetDpiForWindow(hwnd);
      params->rgrc[0].top = original_top +
          GetSystemMetricsForDpi(SM_CYFRAME, dpi) +
          GetSystemMetricsForDpi(SM_CXPADDEDBORDER, dpi);
    } else {
      params->rgrc[0].top = original_top;
    }
    return 0;
  }
  if (message == WM_QUERYENDSESSION) {
    return TRUE;
  }
  if (message == WM_ENDSESSION) {
    if (wparam == TRUE) {
      Destroy();
      return 0;
    }
  }
  if (message == WM_CLOSE) {
    if (AddTrayIcon()) {
      ShowWindow(hwnd, SW_HIDE);
    } else {
      // Never hide an application that the user cannot restore or exit.
      RestoreFromTray();
    }
    return 0;
  }
  if (message == kTrayMessage) {
    switch (LOWORD(lparam)) {
      case NIN_SELECT:
      case NIN_KEYSELECT:
      case WM_LBUTTONUP:
      case WM_LBUTTONDBLCLK:
        RestoreFromTray();
        break;
      case WM_CONTEXTMENU:
        ShowTrayMenu();
        break;
    }
    return 0;
  }
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      if (flutter_controller_) {
        flutter_controller_->engine()->ReloadSystemFonts();
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
