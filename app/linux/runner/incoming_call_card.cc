#include "incoming_call_card.h"

#include <gio/gunixinputstream.h>
#include <gtk/gtk.h>
#include <unistd.h>

#include <cstdio>
#include <cstdlib>
#include <cstring>

const char kCardArgument[] = "--incoming-call-card";

namespace {

constexpr char kInfoType[] = "(sssssb)";
constexpr int kWidth = 320;
constexpr int kShadow = 36;  // Room for the shadow: the CSS margin below.
constexpr int kTopMargin = 16;

// Same sizes and colors as the macOS card (IncomingCallPanel).
constexpr char kStyle[] = R"(
window { background: transparent; }
.card { border-radius: 14px; padding: 16px 18px; }
.composited .card { margin: 36px; box-shadow: 0 6px 18px rgba(0,0,0,0.35); }
.light .card { background: #f3f3f5; border: 1px solid rgba(0,0,0,0.14); }
.dark .card { background: #2c2c2f; border: 1px solid rgba(255,255,255,0.16); }
.square .card { border-radius: 0; }
.title, .detail { font-size: 13px; }
.caller { font-size: 18px; font-weight: 600; }
.light .title, .light .detail { color: #63636a; }
.dark .title, .dark .detail { color: #a9a9b0; }
.light .caller { color: #1c1c1e; }
.dark .caller { color: #ffffff; }
.card button {
  min-height: 32px; padding: 0 12px; border: none; border-radius: 8px;
  box-shadow: none; text-shadow: none; -gtk-icon-shadow: none; outline: none;
  background-image: none; color: #ffffff; font-size: 14px; font-weight: 500;
}
.card button label { color: #ffffff; }
.card button.decline { background-color: #c72929; }
.card button.decline:hover { background-color: #b32424; }
.card button.decline:active { background-color: #951f1f; }
.card button.answer { background-color: #1c7d38; }
.card button.answer:hover { background-color: #196f32; }
.card button.answer:active { background-color: #155e2a; }
)";

// Tells the softphone what was chosen and leaves.
gboolean Finish(gpointer line) {
  printf("%s\n", static_cast<const char*>(line));
  fflush(stdout);
  gtk_main_quit();
  return G_SOURCE_REMOVE;
}

void OnDecline(GtkButton*, gpointer) {
  Finish(const_cast<char*>("decline"));
}

// The softphone comes to the front with the time of this click. Wayland wants a
// token instead: the id of a startup notification started here with that time.
void OnAnswer(GtkButton* button, gpointer) {
  const guint32 time = gtk_get_current_event_time();
  GdkDisplay* display = gtk_widget_get_display(GTK_WIDGET(button));
  g_autoptr(GdkAppLaunchContext) context =
      gdk_display_get_app_launch_context(display);
  gdk_app_launch_context_set_timestamp(context, time);
  g_autoptr(GAppInfo) app = g_app_info_create_from_commandline(
      "/proc/self/exe", APPLICATION_ID,
      G_APP_INFO_CREATE_SUPPORTS_STARTUP_NOTIFICATION, nullptr);
  g_autofree gchar* token =
      app == nullptr ? nullptr
                     : g_app_launch_context_get_startup_notify_id(
                           G_APP_LAUNCH_CONTEXT(context), app, nullptr);
  gdk_display_sync(display);
  gtk_widget_hide(gtk_widget_get_toplevel(GTK_WIDGET(button)));
  // The compositor has to read the notification before the token is used.
  g_timeout_add_full(
      G_PRIORITY_DEFAULT, 50, Finish,
      g_strdup_printf("answer %u %s", time, token == nullptr ? "" : token),
      g_free);
}

// The softphone closed the pipe (or died): the call no longer rings.
gboolean OnParentGone(GObject*, gpointer) {
  gtk_main_quit();
  return G_SOURCE_REMOVE;
}

GtkWidget* Label(const char* text, const char* style) {
  GtkWidget* label = gtk_label_new(text);
  gtk_label_set_xalign(GTK_LABEL(label), 0);
  gtk_label_set_ellipsize(GTK_LABEL(label), PANGO_ELLIPSIZE_END);
  gtk_style_context_add_class(gtk_widget_get_style_context(label), style);
  return label;
}

GtkWidget* Button(const char* text, const char* style, GCallback clicked) {
  GtkWidget* button = gtk_button_new_with_label(text);
  gtk_widget_set_can_focus(button, FALSE);
  gtk_style_context_add_class(gtk_widget_get_style_context(button), style);
  g_signal_connect(button, "clicked", clicked, nullptr);
  return button;
}

// The transparent margin is not part of the card: clicks there go to whatever
// is below.
void OnCardAllocated(GtkWidget* card, GdkRectangle* area, gpointer window) {
  cairo_region_t* region = cairo_region_create_rectangle(area);
  gtk_widget_input_shape_combine_region(GTK_WIDGET(window), region);
  cairo_region_destroy(region);
}

GtkWidget* BuildWindow(const char* title, const char* caller,
                       const char* detail, const char* answer,
                       const char* decline, bool dark) {
  GtkWidget* window = gtk_window_new(GTK_WINDOW_POPUP);
  gtk_window_set_title(GTK_WINDOW(window), title);
  gtk_window_set_type_hint(GTK_WINDOW(window),
                           GDK_WINDOW_TYPE_HINT_NOTIFICATION);
  GdkScreen* screen = gtk_widget_get_screen(window);
  GdkVisual* visual = gdk_screen_get_rgba_visual(screen);
  const bool composited =
      visual != nullptr && gdk_screen_is_composited(screen);
  if (composited) gtk_widget_set_visual(window, visual);
  GtkStyleContext* style = gtk_widget_get_style_context(window);
  gtk_style_context_add_class(style, dark ? "dark" : "light");
  gtk_style_context_add_class(style, composited ? "composited" : "square");

  GtkWidget* texts = gtk_box_new(GTK_ORIENTATION_VERTICAL, 2);
  gtk_container_add(GTK_CONTAINER(texts), Label(title, "title"));
  gtk_container_add(GTK_CONTAINER(texts), Label(caller, "caller"));
  if (*detail != '\0') {
    gtk_container_add(GTK_CONTAINER(texts), Label(detail, "detail"));
  }

  GtkWidget* buttons = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 10);
  gtk_box_set_homogeneous(GTK_BOX(buttons), TRUE);
  gtk_box_pack_start(GTK_BOX(buttons),
                     Button(decline, "decline", G_CALLBACK(OnDecline)), TRUE,
                     TRUE, 0);
  gtk_box_pack_start(GTK_BOX(buttons),
                     Button(answer, "answer", G_CALLBACK(OnAnswer)), TRUE, TRUE,
                     0);

  GtkWidget* card = gtk_box_new(GTK_ORIENTATION_VERTICAL, 14);
  gtk_style_context_add_class(gtk_widget_get_style_context(card), "card");
  gtk_container_add(GTK_CONTAINER(card), texts);
  gtk_container_add(GTK_CONTAINER(card), buttons);
  // The CSS margin counts as part of the requested size.
  gtk_widget_set_size_request(card, kWidth + (composited ? 2 * kShadow : 0),
                              -1);
  gtk_container_add(GTK_CONTAINER(window), card);
  if (composited) {
    g_signal_connect(card, "size-allocate", G_CALLBACK(OnCardAllocated),
                     window);
  }
  gtk_widget_show_all(card);

  // Top center of the main screen.
  GdkDisplay* display = gdk_screen_get_display(screen);
  GdkMonitor* monitor = gdk_display_get_primary_monitor(display);
  if (monitor == nullptr) monitor = gdk_display_get_monitor(display, 0);
  GdkRectangle area = {};
  if (monitor != nullptr) gdk_monitor_get_workarea(monitor, &area);
  int width = 0;
  gtk_widget_get_preferred_width(window, nullptr, &width);
  gtk_window_set_default_size(GTK_WINDOW(window), width, -1);
  gtk_window_move(GTK_WINDOW(window), area.x + (area.width - width) / 2,
                  area.y + kTopMargin - (composited ? kShadow : 0));
  return window;
}

}  // namespace

int RunIncomingCallCard(int argc, char** argv) {
  if (!gtk_init_check(&argc, &argv)) return EXIT_FAILURE;  // No X server.

  // The call comes through stdin: arguments are visible to every user.
  g_autoptr(GInputStream) input = g_unix_input_stream_new(STDIN_FILENO, FALSE);
  g_autoptr(GDataInputStream) lines = g_data_input_stream_new(input);
  g_autofree gchar* line =
      g_data_input_stream_read_line(lines, nullptr, nullptr, nullptr);
  g_autoptr(GVariant) info =
      line == nullptr ? nullptr
                      : g_variant_parse(G_VARIANT_TYPE(kInfoType), line,
                                        nullptr, nullptr, nullptr);
  if (info == nullptr) return EXIT_FAILURE;
  const gchar *title, *caller, *detail, *answer, *decline;
  gboolean dark;
  g_variant_get(info, "(&s&s&s&s&sb)", &title, &caller, &detail, &answer,
                &decline, &dark);

  g_autoptr(GtkCssProvider) css = gtk_css_provider_new();
  gtk_css_provider_load_from_data(css, kStyle, -1, nullptr);
  gtk_style_context_add_provider_for_screen(
      gdk_screen_get_default(), GTK_STYLE_PROVIDER(css),
      GTK_STYLE_PROVIDER_PRIORITY_USER);

  g_autoptr(GSource) closed = g_pollable_input_stream_create_source(
      G_POLLABLE_INPUT_STREAM(input), nullptr);
  g_source_set_callback(closed, G_SOURCE_FUNC(OnParentGone), nullptr, nullptr);
  g_source_attach(closed, nullptr);

  gtk_widget_show(
      BuildWindow(title, caller, detail, answer, decline, dark != FALSE));
  gtk_main();
  return EXIT_SUCCESS;
}

IncomingCallCard::IncomingCallCard(const IncomingCallInfo& info,
                                   Callback callback)
    : callback_(std::move(callback)), cancellable_(g_cancellable_new()) {
  g_autoptr(GSubprocessLauncher) launcher = g_subprocess_launcher_new(
      static_cast<GSubprocessFlags>(G_SUBPROCESS_FLAGS_STDIN_PIPE |
                                    G_SUBPROCESS_FLAGS_STDOUT_PIPE));
  g_subprocess_launcher_setenv(launcher, "GDK_BACKEND", "x11", TRUE);
  g_autoptr(GError) error = nullptr;
  // Works also after an update replaced the file on disk.
  process_ = g_subprocess_launcher_spawn(launcher, &error, "/proc/self/exe",
                                         kCardArgument, nullptr);
  if (process_ == nullptr) {
    g_warning("No incoming call card: %s", error->message);
  } else {
    g_autoptr(GVariant) message = g_variant_ref_sink(g_variant_new(
        kInfoType, info.title.c_str(), info.caller.c_str(), info.detail.c_str(),
        info.answer.c_str(), info.decline.c_str(), info.dark));
    g_autofree gchar* text = g_variant_print(message, FALSE);
    g_autofree gchar* line = g_strconcat(text, "\n", nullptr);
    // Far below the size of the pipe: does not block.
    g_output_stream_write_all(g_subprocess_get_stdin_pipe(process_), line,
                              strlen(line), nullptr, nullptr, nullptr);
    output_ =
        g_data_input_stream_new(g_subprocess_get_stdout_pipe(process_));
  }
  if (output_ != nullptr) {
    g_data_input_stream_read_line_async(output_, G_PRIORITY_DEFAULT,
                                        cancellable_, OnLine, this);
  }
}

IncomingCallCard::~IncomingCallCard() {
  g_cancellable_cancel(cancellable_);
  g_clear_object(&cancellable_);
  g_clear_object(&output_);
  if (process_ != nullptr) {
    // The card also leaves by itself when its input closes.
    g_subprocess_send_signal(process_, SIGTERM);
    g_clear_object(&process_);
  }
}

void IncomingCallCard::OnLine(GObject* source, GAsyncResult* result,
                              gpointer user_data) {
  g_autoptr(GError) error = nullptr;
  g_autofree gchar* line = g_data_input_stream_read_line_finish(
      G_DATA_INPUT_STREAM(source), result, nullptr, &error);
  // Cancelled means the object is gone: do not touch it.
  if (g_error_matches(error, G_IO_ERROR, G_IO_ERROR_CANCELLED)) return;

  Result choice = Result::kFailed;
  guint32 time = 0;
  std::string token;
  if (line != nullptr) {
    if (strcmp(line, "decline") == 0) choice = Result::kDecline;
    if (g_str_has_prefix(line, "answer ")) {
      choice = Result::kAnswer;
      gchar* rest = nullptr;
      time = static_cast<guint32>(
          g_ascii_strtoull(line + strlen("answer "), &rest, 10));
      if (*rest == ' ') token = rest + 1;
    }
  }
  // The callback may delete the object.
  const Callback callback = static_cast<IncomingCallCard*>(user_data)->callback_;
  callback(choice, time, token);
}
