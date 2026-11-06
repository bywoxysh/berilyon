#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <flutter/encodable_value.h>

#include <memory>
#include <shellapi.h>

#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  bool AddTrayIcon();
  void RemoveTrayIcon();
  void RestoreFromTray();
  void ShowTrayMenu();
  void SetFullScreen(bool enable);
  void SetCustomFrame(bool enable);

  NOTIFYICONDATAW tray_icon_{};
  bool tray_icon_added_ = false;
  UINT taskbar_created_message_ = 0;
  bool is_muted_ = false;
  bool is_deafened_ = false;
  bool is_showing_tray_menu_ = false;

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> tray_channel_;

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> noise_channel_;

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> window_channel_;
  bool fullscreen_ = false;
  bool custom_frame_ = false;
  WINDOWPLACEMENT saved_placement_{};
  LONG_PTR saved_style_ = 0;

  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
