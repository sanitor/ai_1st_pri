#include "flutter_window.h"

#include <windowsx.h>

#include <cstdint>
#include <vector>

using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;
#include <optional>

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

LRESULT CALLBACK FlutterWindow::ChildWindowProc(HWND window, UINT message,
                                                WPARAM wparam,
                                                LPARAM lparam) noexcept {
  auto* owner = reinterpret_cast<FlutterWindow*>(
      GetPropW(window, L"AI1ST_FLUTTER_WINDOW"));
  if (owner != nullptr) {
    if (message == WM_NCHITTEST) {
      POINT point = {GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
      ScreenToClient(window, &point);
      if (!owner->IsInteractivePoint(point)) return HTTRANSPARENT;
    }
    if (owner->original_child_proc_ != nullptr) {
      return CallWindowProcW(owner->original_child_proc_, window, message,
                             wparam, lparam);
    }
  }
  return DefWindowProcW(window, message, wparam, lparam);
}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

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

  overlay_channel_ = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      flutter_controller_->engine()->messenger(), "ai1st/overlay",
      &flutter::StandardMethodCodec::GetInstance());
  overlay_channel_->SetMethodCallHandler(
      [this](const auto& call, auto result) {
        if (call.method_name() != "setInteractiveRegions") {
          result->NotImplemented();
          return;
        }

        const auto* list = std::get_if<EncodableList>(call.arguments());
        if (list == nullptr) {
          result->Error("invalid_regions", "Expected a list of rectangles.");
          return;
        }

        std::vector<RECT> regions;
        for (const auto& value : *list) {
          const auto* map = std::get_if<EncodableMap>(&value);
          if (map == nullptr) {
            result->Error("invalid_region", "Expected a rectangle map.");
            return;
          }

          auto integer = [&map](const char* key) -> LONG {
            const auto found = map->find(EncodableValue(key));
            if (found == map->end()) return 0;
            if (const auto* number = std::get_if<int32_t>(&found->second)) {
              return static_cast<LONG>(*number);
            }
            if (const auto* number = std::get_if<int64_t>(&found->second)) {
              return static_cast<LONG>(*number);
            }
            return 0;
          };

          const LONG x = integer("x");
          const LONG y = integer("y");
          const LONG width = integer("width");
          const LONG height = integer("height");
          regions.push_back(RECT{x, y, x + width, y + height});
        }

        SetInteractiveRegions(regions);
        result->Success(EncodableValue(static_cast<int64_t>(regions.size())));
      });
  flutter_view_handle_ = flutter_controller_->view()->GetNativeWindow();
  SetChildContent(flutter_view_handle_);
  SetPropW(flutter_view_handle_, L"AI1ST_FLUTTER_WINDOW", this);
  original_child_proc_ = reinterpret_cast<WNDPROC>(SetWindowLongPtrW(
      flutter_view_handle_, GWLP_WNDPROC,
      reinterpret_cast<LONG_PTR>(&FlutterWindow::ChildWindowProc)));

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  overlay_channel_ = nullptr;
  if (flutter_view_handle_ != nullptr) {
    if (original_child_proc_ != nullptr) {
      SetWindowLongPtrW(flutter_view_handle_, GWLP_WNDPROC,
                        reinterpret_cast<LONG_PTR>(original_child_proc_));
    }
    RemovePropW(flutter_view_handle_, L"AI1ST_FLUTTER_WINDOW");
    flutter_view_handle_ = nullptr;
    original_child_proc_ = nullptr;
  }
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

void FlutterWindow::SetInteractiveRegions(
    const std::vector<RECT>& regions) {
  interactive_regions_ = regions;
  const HWND window = GetHandle();
  if (window == nullptr) return;

  POINT client_origin = {0, 0};
  RECT window_bounds{};
  ClientToScreen(window, &client_origin);
  GetWindowRect(window, &window_bounds);
  const LONG offset_x = client_origin.x - window_bounds.left;
  const LONG offset_y = client_origin.y - window_bounds.top;

  HRGN combined = CreateRectRgn(0, 0, 0, 0);
  for (const auto& region : regions) {
    HRGN rectangle = CreateRectRgn(
        region.left + offset_x, region.top + offset_y,
        region.right + offset_x, region.bottom + offset_y);
    CombineRgn(combined, combined, rectangle, RGN_OR);
    DeleteObject(rectangle);
  }
  if (SetWindowRgn(window, combined, TRUE) == 0) {
    DeleteObject(combined);
  }
}

bool FlutterWindow::IsInteractivePoint(POINT point) const {
  for (const auto& region : interactive_regions_) {
    if (PtInRect(&region, point)) return true;
  }
  return false;
}

LRESULT FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                                      WPARAM const wparam,
                                      LPARAM const lparam) noexcept {
  if (message == WM_NCHITTEST) {
    POINT point = {GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
    ScreenToClient(hwnd, &point);
    return IsInteractivePoint(point) ? HTCLIENT : HTTRANSPARENT;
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

  if (message == WM_FONTCHANGE && flutter_controller_) {
    flutter_controller_->engine()->ReloadSystemFonts();
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
