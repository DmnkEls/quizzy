import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Returns to the Sets overview. Pops when the Sets overview is underneath,
/// so the system back button keeps working afterwards. Replacing the stack
/// with `go` would leave the Sets page as the first screen, and Android back
/// would then close the app.
void backToSets(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go('/sets');
  }
}
