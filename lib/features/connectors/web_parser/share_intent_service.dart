import 'dart:async';

import 'package:receive_sharing_intent/receive_sharing_intent.dart';

/// Listens for URLs shared from Safari / Chrome / other apps via iOS Share Extension
/// or Android ACTION_SEND intent.
class ShareIntentService {
  StreamSubscription<List<SharedMediaFile>>? _sub;

  /// Extracts the first http(s) URL from shared text (e.g. "Title https://example.com").
  static String? extractFirstUrl(String rawText) {
    final match = RegExp(r'https?://[^\s<>"]+').firstMatch(rawText.trim());
    return match?.group(0);
  }

  void listen({required void Function(String url) onUrlReceived}) {
    // 1. Handle URLs shared while the app is already running
    _sub = ReceiveSharingIntent.instance.getMediaStream().listen(
      (files) => _handleFiles(files, onUrlReceived),
      onError: (_) {},
    );

    // 2. Handle URL that launched the app from cold start
    ReceiveSharingIntent.instance.getInitialMedia().then((files) {
      _handleFiles(files, onUrlReceived);
      ReceiveSharingIntent.instance.reset();
    }).catchError((_) {});
  }

  void _handleFiles(
    List<SharedMediaFile> files,
    void Function(String url) onUrlReceived,
  ) {
    for (final file in files) {
      final url = extractFirstUrl(file.path);
      if (url != null) {
        onUrlReceived(url);
        return;
      }
    }
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
  }
}
