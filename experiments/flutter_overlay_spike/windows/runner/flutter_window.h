#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <windows.h>

#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/standard_method_codec.h>

#include <memory>
#include <vector>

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


  void SetInteractiveRegions(const std::vector<RECT>& regions);

  bool IsInteractivePoint(POINT point) const;

  static LRESULT CALLBACK ChildWindowProc(HWND window, UINT message,
                                          WPARAM wparam,
                                          LPARAM lparam) noexcept;
 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  std::vector<RECT> interactive_regions_;

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> overlay_channel_;

  HWND flutter_view_handle_ = nullptr;
  WNDPROC original_child_proc_ = nullptr;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
