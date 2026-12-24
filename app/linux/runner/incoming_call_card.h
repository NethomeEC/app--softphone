#ifndef RUNNER_INCOMING_CALL_CARD_H_
#define RUNNER_INCOMING_CALL_CARD_H_

#include <gio/gio.h>

#include <functional>
#include <string>

// Card with Answer/Decline above every window, also over full-screen apps, like
// the one on macOS. Wayland does not let an app place a window on top, so the
// card is an X11 override-redirect window (XWayland there). It runs in its own
// process, this same program with kCardArgument: GDK ends the process when the
// X server goes away, and that must never take the softphone down.
struct IncomingCallInfo {
  std::string title;
  std::string caller;
  std::string detail;  // Empty: not shown.
  std::string answer;
  std::string decline;
  bool dark = false;
};

class IncomingCallCard {
 public:
  enum class Result { kAnswer, kDecline, kFailed };
  // To bring the app to the front after kAnswer: |time| of the click on X11,
  // activation |token| on Wayland.
  using Callback = std::function<void(Result result, guint32 time,
                                      const std::string& token)>;

  IncomingCallCard(const IncomingCallInfo& info, Callback callback);
  ~IncomingCallCard();  // Closes the card.

  IncomingCallCard(const IncomingCallCard&) = delete;
  IncomingCallCard& operator=(const IncomingCallCard&) = delete;

 private:
  static void OnLine(GObject* source, GAsyncResult* result, gpointer self);

  Callback callback_;
  GCancellable* cancellable_ = nullptr;
  GSubprocess* process_ = nullptr;
  GDataInputStream* output_ = nullptr;
};

extern const char kCardArgument[];

// Body of the card process. Returns its exit code.
int RunIncomingCallCard(int argc, char** argv);

#endif  // RUNNER_INCOMING_CALL_CARD_H_
