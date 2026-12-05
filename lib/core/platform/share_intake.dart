import 'dart:async';

import 'package:receive_sharing_intent/receive_sharing_intent.dart';

/// Files other apps hand to LanShare ("Share → LanShare", docs/PLAN.md §5.1).
abstract interface class ShareIntake {
  /// Files that launched the app, if any.
  Future<List<String>> initial();

  /// Files shared while the app is running.
  Stream<List<String>> get incoming;

  /// Marks the current share as handled, so it isn't delivered again.
  Future<void> done();
}

/// Android share sheet, via receive_sharing_intent. The plugin copies
/// content URIs to app storage, so these are plain file paths.
class PluginShareIntake implements ShareIntake {
  ReceiveSharingIntent get _plugin => ReceiveSharingIntent.instance;

  static List<String> _paths(List<SharedMediaFile> files) => [
    for (final f in files)
      if (f.type != SharedMediaType.text && f.type != SharedMediaType.url)
        f.path,
  ];

  @override
  Future<List<String>> initial() async {
    try {
      return _paths(await _plugin.getInitialMedia());
    } on Object {
      return const [];
    }
  }

  @override
  Stream<List<String>> get incoming => _plugin
      .getMediaStream()
      .map(_paths)
      .handleError((Object _) {})
      .where((p) => p.isNotEmpty);

  @override
  Future<void> done() async {
    try {
      await _plugin.reset();
    } on Object {
      // Nothing to reset.
    }
  }
}

/// Platforms without a share entry yet (iOS needs a share extension).
class NoShareIntake implements ShareIntake {
  const NoShareIntake();

  @override
  Future<List<String>> initial() async => const [];

  @override
  Stream<List<String>> get incoming => const Stream.empty();

  @override
  Future<void> done() async {}
}
