import 'package:flutter/foundation.dart';

import '../engine/pick_result.dart';

/// App navigation tabs: Send, History, Settings.
abstract final class ShellTab {
  static const send = 0;
  static const home = 0;
  static const nearby = 0;
  static const history = 1;
  static const settings = 2;
}

/// A screen pushed over the shell (e.g. "Send more" after a transfer)
/// sets this; the shell switches to that tab and clears it.
final ValueNotifier<int?> shellTabRequest = ValueNotifier<int?>(null);

/// Set just before switching to Send, so that screen picks this device.
final ValueNotifier<String?> pendingSendTarget = ValueNotifier<String?>(null);

/// D1: files shared from another app, waiting for the Send screen.
final ValueNotifier<PickResult?> sharedFilesInbox = ValueNotifier<PickResult?>(
  null,
);

/// D1: hands shared files to the Send screen and opens the Send tab.
void deliverShared(PickResult r, {ValueNotifier<PickResult?>? inbox}) {
  if (r.files.isEmpty && r.skipped.total == 0) return;
  (inbox ?? sharedFilesInbox).value = r;
  shellTabRequest.value = ShellTab.send;
}
