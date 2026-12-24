#include "incoming_call_alerts.h"

#ifdef GDK_WINDOWING_WAYLAND
#include <gdk/gdkwayland.h>
#endif
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include <cstring>

namespace {

constexpr char kBusName[] = "org.freedesktop.Notifications";
constexpr char kBusPath[] = "/org/freedesktop/Notifications";

// The call a pending Notify request belongs to.
struct PendingNotification {
  IncomingCallAlerts* alerts;
  int64_t call_id;
};

std::string LookupString(FlValue* map, const char* key, const char* fallback) {
  if (map == nullptr || fl_value_get_type(map) != FL_VALUE_TYPE_MAP) {
    return fallback;
  }
  FlValue* value = fl_value_lookup_string(map, key);
  if (value == nullptr || fl_value_get_type(value) != FL_VALUE_TYPE_STRING) {
    return fallback;
  }
  return fl_value_get_string(value);
}

bool LookupBool(FlValue* map, const char* key) {
  FlValue* value = fl_value_lookup_string(map, key);
  return value != nullptr && fl_value_get_type(value) == FL_VALUE_TYPE_BOOL &&
         fl_value_get_bool(value);
}

int64_t LookupInt(FlValue* map, const char* key) {
  if (map == nullptr || fl_value_get_type(map) != FL_VALUE_TYPE_MAP) return -1;
  FlValue* value = fl_value_lookup_string(map, key);
  if (value == nullptr || fl_value_get_type(value) != FL_VALUE_TYPE_INT) {
    return -1;
  }
  return fl_value_get_int(value);
}

}  // namespace

IncomingCallAlerts::IncomingCallAlerts(FlBinaryMessenger* messenger,
                                       GtkWindow* window)
    : window_(window), cancellable_(g_cancellable_new()) {
  g_object_add_weak_pointer(G_OBJECT(window_),
                            reinterpret_cast<gpointer*>(&window_));
  g_signal_connect(window_, "notify::is-active", G_CALLBACK(OnActiveChanged),
                   this);
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  channel_ = fl_method_channel_new(messenger, "librevoice/system",
                                   FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel_, OnMethodCall, this,
                                            nullptr);
  g_bus_get(G_BUS_TYPE_SESSION, cancellable_, OnBusReady, this);
}

IncomingCallAlerts::~IncomingCallAlerts() {
  Dismiss();
  g_cancellable_cancel(cancellable_);
  g_object_unref(cancellable_);
  if (bus_ != nullptr) {
    g_dbus_connection_signal_unsubscribe(bus_, subscription_);
    // The process is about to exit: make sure CloseNotification goes out.
    g_dbus_connection_flush_sync(bus_, nullptr, nullptr);
    g_object_unref(bus_);
  }
  fl_method_channel_set_method_call_handler(channel_, nullptr, nullptr,
                                            nullptr);
  g_object_unref(channel_);
  if (window_ != nullptr) {
    g_signal_handlers_disconnect_by_data(window_, this);
    g_object_remove_weak_pointer(G_OBJECT(window_),
                                 reinterpret_cast<gpointer*>(&window_));
  }
}

void IncomingCallAlerts::OnBusReady(GObject* source, GAsyncResult* result,
                                    gpointer user_data) {
  g_autoptr(GError) error = nullptr;
  GDBusConnection* bus = g_bus_get_finish(result, &error);
  if (bus == nullptr) {
    // Cancelled means the object is gone: do not touch it.
    if (!g_error_matches(error, G_IO_ERROR, G_IO_ERROR_CANCELLED)) {
      g_warning("No session bus, no call notifications: %s", error->message);
    }
    return;
  }
  auto* self = static_cast<IncomingCallAlerts*>(user_data);
  self->bus_ = bus;
  self->subscription_ = g_dbus_connection_signal_subscribe(
      bus, kBusName, kBusName, nullptr, kBusPath, nullptr,
      G_DBUS_SIGNAL_FLAGS_NONE, OnSignal, self, nullptr);
}

void IncomingCallAlerts::OnMethodCall(FlMethodChannel* channel,
                                      FlMethodCall* call, gpointer user_data) {
  auto* self = static_cast<IncomingCallAlerts*>(user_data);
  const gchar* method = fl_method_call_get_name(call);
  FlValue* args = fl_method_call_get_args(call);
  const int64_t call_id = LookupInt(args, "callId");

  g_autoptr(FlMethodResponse) response = nullptr;
  if (strcmp(method, "init") == 0) {
    g_autoptr(FlValue) result = fl_value_new_map();
    fl_value_set_string_take(result, "dnsServers", fl_value_new_list());
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(result));
  } else if (strcmp(method, "reportIncoming") == 0) {
    self->ShowIncoming(call_id, args);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (strcmp(method, "reportConnected") == 0 ||
             strcmp(method, "reportEnded") == 0) {
    if (call_id == self->call_id_) self->Dismiss();
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }
  fl_method_call_respond(call, response, nullptr);
}

void IncomingCallAlerts::ShowIncoming(int64_t call_id, FlValue* args) {
  Dismiss();
  call_id_ = call_id;

  const std::string number = LookupString(args, "number", "");
  const std::string name = LookupString(args, "name", "");
  const bool named = !name.empty() && name != number;
  FlValue* labels = fl_value_lookup_string(args, "labels");
  info_.title = LookupString(labels, "title", "Incoming call");
  info_.caller = named ? name : number;
  info_.detail = named ? number : "";
  info_.answer = LookupString(labels, "answer", "Answer");
  info_.decline = LookupString(labels, "decline", "Decline");
  info_.dark = LookupBool(args, "dark");

  // The taskbar button asks for attention where the desktop has one (X11).
  if (window_ != nullptr && !gtk_window_is_active(window_)) {
    gtk_window_set_urgency_hint(window_, TRUE);
  }
  UpdateCard();
}

void IncomingCallAlerts::Dismiss() {
  if (notification_id_ != 0) CloseNotification(notification_id_);
  notification_id_ = 0;
  call_id_ = -1;
  card_.reset();
  card_failed_ = false;
  activation_token_.clear();
  if (window_ != nullptr) gtk_window_set_urgency_hint(window_, FALSE);
}

// With the app in front the call screen is already there; when the user goes to
// another app while it rings, the card comes back.
void IncomingCallAlerts::UpdateCard() {
  if (call_id_ == -1 || card_failed_) return;
  if (window_ != nullptr && gtk_window_is_active(window_)) {
    card_.reset();
  } else if (card_ == nullptr) {
    card_ = std::make_unique<IncomingCallCard>(
        info_, [this](IncomingCallCard::Result result, guint32 time,
                     const std::string& token) {
          OnCardResult(result, time, token);
        });
  }
}

void IncomingCallAlerts::OnActiveChanged(GObject* window, GParamSpec* property,
                                         gpointer self) {
  static_cast<IncomingCallAlerts*>(self)->UpdateCard();
}

void IncomingCallAlerts::OnCardResult(IncomingCallCard::Result result,
                                      guint32 time, const std::string& token) {
  switch (result) {
    case IncomingCallCard::Result::kAnswer:
      activation_token_ = token;
      PresentWindow(time);
      Send("answer");
      break;
    case IncomingCallCard::Result::kDecline:
      Send("end");
      break;
    case IncomingCallCard::Result::kFailed:
      card_failed_ = true;
      Notify();
      break;
  }
}

// The user chose to come to the app: show the window with the keyboard focus.
void IncomingCallAlerts::PresentWindow(guint32 time) {
  if (window_ == nullptr) return;
#if defined(GDK_WINDOWING_WAYLAND) && GTK_CHECK_VERSION(3, 24, 22)
  GdkDisplay* display = gtk_widget_get_display(GTK_WIDGET(window_));
  if (!activation_token_.empty() && GDK_IS_WAYLAND_DISPLAY(display)) {
    gdk_wayland_display_set_startup_notification_id(display,
                                                    activation_token_.c_str());
  }
#endif
#ifdef GDK_WINDOWING_X11
  if (!activation_token_.empty() &&
      GDK_IS_X11_DISPLAY(gtk_widget_get_display(GTK_WIDGET(window_)))) {
    gdk_notify_startup_complete_with_id(activation_token_.c_str());
  }
#endif
  activation_token_.clear();
  gtk_window_present_with_time(window_, time);
}

void IncomingCallAlerts::Notify() {
  if (bus_ == nullptr) return;
  GVariantBuilder actions;
  g_variant_builder_init(&actions, G_VARIANT_TYPE("as"));
  for (const char* text : {"default", info_.title.c_str(), "answer",
                           info_.answer.c_str(), "decline",
                           info_.decline.c_str()}) {
    g_variant_builder_add(&actions, "s", text);
  }
  GVariantBuilder hints;
  g_variant_builder_init(&hints, G_VARIANT_TYPE("a{sv}"));
  // Critical: stays on screen until the call is answered or ends.
  g_variant_builder_add(&hints, "{sv}", "urgency", g_variant_new_byte(2));
  g_variant_builder_add(&hints, "{sv}", "category",
                        g_variant_new_string("call.incoming"));
  g_variant_builder_add(&hints, "{sv}", "desktop-entry",
                        g_variant_new_string(APPLICATION_ID));
  g_variant_builder_add(&hints, "{sv}", "suppress-sound",
                        g_variant_new_boolean(TRUE));
  // The body accepts markup and the caller chooses the name: escape it.
  const std::string body = info_.detail.empty()
                               ? info_.caller
                               : info_.caller + " · " + info_.detail;
  g_autofree gchar* escaped = g_markup_escape_text(body.c_str(), -1);
  g_dbus_connection_call(
      bus_, kBusName, kBusPath, kBusName, "Notify",
      g_variant_new("(susssasa{sv}i)", g_get_application_name(), 0u,
                    APPLICATION_ID, info_.title.c_str(), escaped, &actions, &hints,
                    0),
      G_VARIANT_TYPE("(u)"), G_DBUS_CALL_FLAGS_NONE, -1, cancellable_,
      OnNotified, new PendingNotification{this, call_id_});
}

void IncomingCallAlerts::OnNotified(GObject* source, GAsyncResult* result,
                                    gpointer data) {
  auto* pending = static_cast<PendingNotification*>(data);
  IncomingCallAlerts* self = pending->alerts;
  const int64_t call_id = pending->call_id;
  delete pending;

  g_autoptr(GError) error = nullptr;
  g_autoptr(GVariant) reply =
      g_dbus_connection_call_finish(G_DBUS_CONNECTION(source), result, &error);
  if (reply == nullptr) {
    if (!g_error_matches(error, G_IO_ERROR, G_IO_ERROR_CANCELLED)) {
      g_warning("Call notification failed: %s", error->message);
    }
    return;
  }
  guint32 id = 0;
  g_variant_get(reply, "(u)", &id);
  if (self->call_id_ == call_id) {
    self->notification_id_ = id;
  } else {
    self->CloseNotification(id);  // The call ended in the meantime.
  }
}

void IncomingCallAlerts::CloseNotification(guint32 id) {
  if (bus_ == nullptr) return;
  g_dbus_connection_call(bus_, kBusName, kBusPath, kBusName,
                         "CloseNotification", g_variant_new("(u)", id), nullptr,
                         G_DBUS_CALL_FLAGS_NONE, -1, nullptr, nullptr, nullptr);
}

void IncomingCallAlerts::OnSignal(GDBusConnection* bus, const gchar* sender,
                                  const gchar* path, const gchar* interface,
                                  const gchar* signal, GVariant* parameters,
                                  gpointer user_data) {
  auto* self = static_cast<IncomingCallAlerts*>(user_data);
  const bool token = strcmp(signal, "ActivationToken") == 0;
  if (!token && strcmp(signal, "ActionInvoked") != 0) return;
  if (!g_variant_is_of_type(parameters, G_VARIANT_TYPE("(us)"))) return;

  guint32 id = 0;
  const gchar* value = nullptr;
  g_variant_get(parameters, "(u&s)", &id, &value);
  // The signals reach every app: only ours, and only while it rings.
  if (id == 0 || id != self->notification_id_) return;

  if (token) {
    self->activation_token_ = value;  // Sent right before ActionInvoked.
  } else if (strcmp(value, "decline") == 0) {
    self->Send("end");
  } else {
    self->PresentWindow(GDK_CURRENT_TIME);
    if (strcmp(value, "answer") == 0) self->Send("answer");
  }
}

void IncomingCallAlerts::Send(const char* method) {
  g_autoptr(FlValue) args = fl_value_new_map();
  fl_value_set_string_take(args, "callId", fl_value_new_int(call_id_));
  fl_method_channel_invoke_method(channel_, method, args, nullptr, nullptr,
                                  nullptr);
}
