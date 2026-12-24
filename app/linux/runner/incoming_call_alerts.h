#ifndef RUNNER_INCOMING_CALL_ALERTS_H_
#define RUNNER_INCOMING_CALL_ALERTS_H_

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>

#include <cstdint>
#include <memory>
#include <string>

#include "incoming_call_card.h"

// `librevoice/system` channel on Linux: makes an incoming call visible when the
// window is minimized or behind another app, with a card above everything
// (IncomingCallCard). Without an X server (no XWayland), a desktop notification
// with Answer/Decline (org.freedesktop.Notifications). The SIP engine plays the
// ringtone.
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

  static void OnActiveChanged(GObject* window, GParamSpec* property,
                              gpointer self);

  void ShowIncoming(int64_t call_id, FlValue* args);
  void Dismiss();
  void UpdateCard();
  void OnCardResult(IncomingCallCard::Result result, guint32 time,
                    const std::string& token);
  void PresentWindow(guint32 time);
  void Notify();
  void CloseNotification(guint32 id);
  void Send(const char* method);

  FlMethodChannel* channel_ = nullptr;
  GtkWindow* window_ = nullptr;  // Weak: null once destroyed.
  GDBusConnection* bus_ = nullptr;
  GCancellable* cancellable_ = nullptr;
  guint subscription_ = 0;

  int64_t call_id_ = -1;  // Ringing call, or -1.
  IncomingCallInfo info_;
  std::unique_ptr<IncomingCallCard> card_;
  bool card_failed_ = false;
  guint32 notification_id_ = 0;
  std::string activation_token_;
};

#endif  // RUNNER_INCOMING_CALL_ALERTS_H_
