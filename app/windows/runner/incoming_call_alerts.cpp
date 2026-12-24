#include "incoming_call_alerts.h"

#include <flutter/standard_method_codec.h>

#include <string>
#include <variant>

namespace {

int64_t CallId(const flutter::EncodableValue* arguments) {
  const auto* map =
      arguments ? std::get_if<flutter::EncodableMap>(arguments) : nullptr;
  if (!map) {
    return -1;
  }
  const auto it = map->find(flutter::EncodableValue("callId"));
  return it == map->end() ? -1 : it->second.TryGetLongValue().value_or(-1);
}

void Flash(HWND window, DWORD flags) {
  FLASHWINFO info = {};
  info.cbSize = sizeof(info);
  info.hwnd = window;
  info.dwFlags = flags;
  ::FlashWindowEx(&info);
}

void SetTopmost(HWND window, bool topmost) {
  ::SetWindowPos(window, topmost ? HWND_TOPMOST : HWND_NOTOPMOST, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
}

}  // namespace

IncomingCallAlerts::IncomingCallAlerts(flutter::BinaryMessenger* messenger,
                                       HWND window)
    : window_(window),
      channel_(
          std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
              messenger, "librevoice/system",
              &flutter::StandardMethodCodec::GetInstance())) {
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        const std::string& method = call.method_name();
        if (method == "init") {
          result->Success(flutter::EncodableValue(flutter::EncodableMap{
              {flutter::EncodableValue("dnsServers"),
               flutter::EncodableValue(flutter::EncodableList{})}}));
        } else if (method == "reportIncoming") {
          ShowIncoming(CallId(call.arguments()));
          result->Success();
        } else if (method == "reportConnected" || method == "reportEnded") {
          if (CallId(call.arguments()) == call_id_) {
            Dismiss();
          }
          result->Success();
        } else {
          result->NotImplemented();
        }
      });
}

IncomingCallAlerts::~IncomingCallAlerts() {
  channel_->SetMethodCallHandler(nullptr);
}

void IncomingCallAlerts::ShowIncoming(int64_t call_id) {
  Dismiss();
  call_id_ = call_id;
  if (::IsIconic(window_)) {
    // Restores it without activating it.
    ::ShowWindow(window_, SW_SHOWNOACTIVATE);
  }
  SetTopmost(window_, true);
  if (::GetForegroundWindow() != window_) {
    // Until the user comes to the window (or the call stops ringing).
    Flash(window_, FLASHW_ALL | FLASHW_TIMERNOFG);
  }
}

void IncomingCallAlerts::Dismiss() {
  if (call_id_ == -1) {
    return;
  }
  call_id_ = -1;
  Flash(window_, FLASHW_STOP);
  SetTopmost(window_, false);
}
