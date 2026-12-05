#include "flutter_window.h"

#include <optional>
#include <string>
#include <vector>

#include "flutter/generated_plugin_registrant.h"
#include "icon_extractor.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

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

  // 注册 Windows 应用图标提取 MethodChannel
  icon_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "windows_app_icon",
          &flutter::StandardMethodCodec::GetInstance());

  icon_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        if (call.method_name() != "getFileIcon") {
          result->NotImplemented();
          return;
        }

        const auto* arguments =
            std::get_if<flutter::EncodableMap>(call.arguments());
        if (!arguments) {
          result->Error("INVALID_ARGUMENT", "Arguments must be a map.");
          return;
        }

        auto path_it = arguments->find(flutter::EncodableValue("path"));
        if (path_it == arguments->end()) {
          result->Error("INVALID_ARGUMENT", "Missing path.");
          return;
        }

        const auto* path = std::get_if<std::string>(&path_it->second);
        if (!path) {
          result->Error("INVALID_ARGUMENT", "path must be a string.");
          return;
        }

        // UTF-8 -> UTF-16
        int required = MultiByteToWideChar(CP_UTF8, 0, path->c_str(), -1,
                                           nullptr, 0);
        if (required <= 0) {
          result->Error("INVALID_PATH", "Invalid UTF-8 path.");
          return;
        }

        std::wstring wide_path(required, L'\0');
        MultiByteToWideChar(CP_UTF8, 0, path->c_str(), -1, wide_path.data(),
                            required);

        auto png = icon_extractor::GetExeIconPng(wide_path, 64);
        if (png.empty()) {
          result->Error("ICON_NOT_FOUND", "Unable to extract icon.");
          return;
        }

        // std::vector<uint8_t> 会被 StandardMethodCodec 序列化为 Uint8List
        result->Success(flutter::EncodableValue(std::move(png)));
      });

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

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
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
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
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
