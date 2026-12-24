#include <cstring>

#include "incoming_call_card.h"
#include "my_application.h"

int main(int argc, char** argv) {
  if (argc > 1 && strcmp(argv[1], kCardArgument) == 0) {
    return RunIncomingCallCard(argc, argv);
  }
  g_autoptr(MyApplication) app = my_application_new();
  return g_application_run(G_APPLICATION(app), argc, argv);
}
