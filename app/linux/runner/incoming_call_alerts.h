#ifndef RUNNER_INCOMING_CALL_ALERTS_H_
#define RUNNER_INCOMING_CALL_ALERTS_H_

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>

#include <cstdint>
#include <string>

// `librevoice/system` channel on Linux: makes an incoming call visible when the
// window is minimized or behind another app. Shows a desktop notification with
// Answer/Decline (org.freedesktop.Notifications, works on X11 and Wayland) and,
// where the window manager allows it (X11), keeps the window above the others
// while it rings. The SIP engine plays the ringtone.
class IncomingCallAlerts {
 public:
  IncomingCallAlerts(FlBinaryMessenger* messenger, GtkWindow* window);
  ~IncomingCallAlerts();

  IncomingCallAlerts(const IncomingCallAlerts&) = delete;
  IncomingCallAlerts& operator=(const IncomingCallAlerts&) = delete;

 private:
  static void OnMethodCall(FlMethodChannel* channel, FlMethodCall* call,
                           gpointer self);
  static void OnBusReady(GObject* source, GAsyncResult* result, gpointer self);
  static void OnNotified(GObject* source, GAsyncResult* result, gpointer data);
  static void OnSignal(GDBusConnection* bus, const gchar* sender,
                       const gchar* path, const gchar* interface,
                       const gchar* signal, GVariant* parameters,
                       gpointer self);

  void ShowIncoming(int64_t call_id, FlValue* args);
  void Dismiss();
  void RaiseWindow();
  void PresentWindow();
  void Notify(const std::string& title, const std::string& body,
              const std::string& answer, const std::string& decline);
  void CloseNotification(guint32 id);
  void Send(const char* method);

  FlMethodChannel* channel_ = nullptr;
  GtkWindow* window_ = nullptr;  // Weak: null once destroyed.
  GDBusConnection* bus_ = nullptr;
  GCancellable* cancellable_ = nullptr;
  guint subscription_ = 0;

  int64_t call_id_ = -1;  // Ringing call, or -1.
  guint32 notification_id_ = 0;
  bool raised_ = false;
  std::string activation_token_;
};

#endif  // RUNNER_INCOMING_CALL_ALERTS_H_
