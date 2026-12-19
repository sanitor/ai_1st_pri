#include "flutter_window.h"

#include <windowsx.h>
#include <shobjidl.h>
#include <wrl/client.h>
#include <algorithm>
#include "utils.h"

#include <cstdint>
#include <vector>

using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;
#include <optional>

#include "flutter/generated_plugin_registrant.h"

namespace {
constexpr UINT_PTR kHitTimer = 0xA11;
using Microsoft::WRL::ComPtr;

void Dock(HWND hwnd) {
  RECT work{};
  if (!SystemParametersInfoW(SPI_GETWORKAREA, 0, &work, 0)) return;
  const LONG width = std::min<LONG>(work.right - work.left,
                                    MulDiv(810, GetDpiForWindow(hwnd), 96));
  SetWindowPos(hwnd, HWND_TOPMOST, work.right - width, work.top, width,
               work.bottom - work.top, SWP_NOACTIVATE);
}

EncodableValue ChooseFolders(HWND owner) {
  ComPtr<IFileOpenDialog> dialog;
  FILEOPENDIALOGOPTIONS options;
  ComPtr<IShellItemArray> items;
  DWORD count = 0;
  if (FAILED(CoCreateInstance(CLSID_FileOpenDialog, nullptr,
                              CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&dialog))) ||
      FAILED(dialog->GetOptions(&options)) ||
      FAILED(dialog->SetOptions(options | FOS_PICKFOLDERS | FOS_FORCEFILESYSTEM |
                                FOS_ALLOWMULTISELECT)) ||
      FAILED(dialog->Show(owner)) || FAILED(dialog->GetResults(&items)) ||
      FAILED(items->GetCount(&count))) return EncodableValue();
  EncodableList paths;
  for (DWORD i = 0; i < count; ++i) {
    ComPtr<IShellItem> item;
    PWSTR path = nullptr;
    if (SUCCEEDED(items->GetItemAt(i, &item)) &&
        SUCCEEDED(item->GetDisplayName(SIGDN_FILESYSPATH, &path))) {
      paths.emplace_back(Utf8FromUtf16(path));
      CoTaskMemFree(path);
    }
  }
  return EncodableValue(paths);
}

BOOL CALLBACK FindOrca(HWND hwnd, LPARAM output) {
  if (!IsWindowVisible(hwnd) || GetWindow(hwnd, GW_OWNER)) return TRUE;
  DWORD pid = 0;
  GetWindowThreadProcessId(hwnd, &pid);
  HANDLE process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
  if (!process) return TRUE;
  wchar_t path[MAX_PATH];
  DWORD size = MAX_PATH;
  const bool found = QueryFullProcessImageNameW(process, 0, path, &size) &&
                     size >= 9 && !_wcsicmp(path + size - 9, L"\\Orca.exe");
  CloseHandle(process);
  if (!found) return TRUE;
  *reinterpret_cast<HWND*>(output) = hwnd;
  return FALSE;
}
}  // namespace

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
        if (call.method_name() == "dockPrimary") {
          Dock(GetHandle());
          SetTimer(GetHandle(), kHitTimer, 16, nullptr);
          result->Success();
          return;
        }
        if (call.method_name() == "chooseProjectFolders") {
          result->Success(ChooseFolders(GetHandle()));
          return;
        }
        if (call.method_name() == "openLink") {
          // Dart Uri serializes non-ASCII characters as percent escapes.
          const auto* url = std::get_if<std::string>(call.arguments());
          if (url && (url->find("http://localhost:") == 0 ||
                      url->find("http://127.0.0.1:") == 0 ||
                      url->find("https://app.t3.codes/threads/") == 0 ||
                      url->find("t3-thread://v2/") == 0) &&
              reinterpret_cast<INT_PTR>(ShellExecuteA(GetHandle(), "open",
                  url->c_str(), nullptr, nullptr, SW_SHOWNORMAL)) > 32) {
            result->Success();
          } else {
            result->Error("open_failed", "Could not open session link.");
          }
          return;
        }
        if (call.method_name() == "revealOrca") {
          HWND target = nullptr;
          EnumWindows(FindOrca, reinterpret_cast<LPARAM>(&target));
          if (target && IsIconic(target)) ShowWindow(target, SW_RESTORE);
          if (target && SetForegroundWindow(target)) {
            result->Success();
          } else {
            result->Error("focus_failed", "Could not activate Orca.");
          }
          return;
        }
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

  // Dart shows the window after configuring transparency and docking.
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
}

bool FlutterWindow::IsInteractivePoint(POINT point) const {
  const UINT dpi = GetDpiForWindow(flutter_view_handle_);
  if (!dpi) return false;
  point.x = static_cast<LONG>(point.x * 96LL / dpi);
  point.y = static_cast<LONG>(point.y * 96LL / dpi);
  for (const auto& region : interactive_regions_) {
    if (PtInRect(&region, point)) return true;
  }
  return false;
}

LRESULT FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                                      WPARAM const wparam,
                                      LPARAM const lparam) noexcept {
  if (message == WM_DISPLAYCHANGE ||
      (message == WM_SETTINGCHANGE && wparam == SPI_SETWORKAREA)) {
    Dock(hwnd);
  }
  // HTTRANSPARENT alone only passes input within the same thread. Keep
  // hover bubbles visible while allowing clicks into other applications.
  if (message == WM_TIMER && wparam == kHitTimer) {
    POINT cursor;
    if (GetCursorPos(&cursor) && ScreenToClient(hwnd, &cursor)) {
      const auto style = GetWindowLongPtrW(hwnd, GWL_EXSTYLE);
      RECT bounds{};
      GetClientRect(hwnd, &bounds);
      // Outside the overlay, stay ready for direct clicks and assistive
      // technology. Do not interrupt an active drag across a transparent gap.
      const bool receive = !PtInRect(&bounds, cursor) ||
                           GetCapture() == flutter_view_handle_ ||
                           IsInteractivePoint(cursor);
      const auto next = receive
          ? style & ~WS_EX_TRANSPARENT
          : style | WS_EX_TRANSPARENT | WS_EX_LAYERED;
      if (style != next) {
        SetWindowLongPtrW(hwnd, GWL_EXSTYLE, next);
        if (!(style & WS_EX_LAYERED) && (next & WS_EX_LAYERED)) {
          SetLayeredWindowAttributes(hwnd, 0, 255, LWA_ALPHA);
        }
      }
    }
    return 0;
  }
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
