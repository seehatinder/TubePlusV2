typedef OnlineStreamRelayHandle = ({
  Uri playUri,
  Future<void> Function() close,
});

Future<OnlineStreamRelayHandle?> startOnlineStreamRelay({
  required Uri sourceUri,
  required Map<String, String> headers,
  int totalBytes = 0,
}) async =>
    null;
