#ifndef RUNNER_INCOMING_CALL_ALERTS_H_
#define RUNNER_INCOMING_CALL_ALERTS_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <cstdint>
#include <memory>

// `librevoice/system` channel on Windows: makes an incoming call visible when
// the window is minimized or behind another app. While it rings, the window
// (with its Answer/Decline buttons) stays above the others without taking the
// keyboard, and its taskbar button flashes. The SIP engine plays the ringtone.
class IncomingCallAlerts {
 public:
  IncomingCallAlerts(flutter::BinaryMessenger* messenger, HWND window);
  ~IncomingCallAlerts();

  IncomingCallAlerts(const IncomingCallAlerts&) = delete;
  IncomingCallAlerts& operator=(const IncomingCallAlerts&) = delete;

 private:
  void ShowIncoming(int64_t call_id);
  void Dismiss();

  HWND window_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  int64_t call_id_ = -1;  // Ringing call, or -1.
};

#endif  // RUNNER_INCOMING_CALL_ALERTS_H_
