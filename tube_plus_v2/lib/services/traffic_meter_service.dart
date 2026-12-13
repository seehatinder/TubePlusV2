import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class TrafficDelta {
  const TrafficDelta({required this.rxBytes, required this.txBytes});

  final int rxBytes;
  final int txBytes;
}

/// Measures real app-wide RX/TX network bytes via Android `TrafficStats`
/// (captures just_audio, video_player, WebView/YouTube IFrame, and HTTP calls).
/// Returns `null` on Web/iOS/unsupported platforms so callers can use fallback metering.
class TrafficMeterService {
  static const _channel = MethodChannel('com.tubepulse/traffic_stats');

  int? _lastRx;
  int? _lastTx;
  bool _nativeUnavailable = false;

  Future<TrafficDelta?> sampleDelta() async {
    if (kIsWeb || _nativeUnavailable) return null;
    try {
      final result =
          await _channel.invokeMapMethod<String, dynamic>('getUidTraffic');
      if (result == null) {
        _nativeUnavailable = true;
        return null;
      }
      final rx = (result['rxBytes'] as num?)?.toInt();
      final tx = (result['txBytes'] as num?)?.toInt();
      if (rx == null || tx == null || rx < 0 || tx < 0) {
        _nativeUnavailable = true;
        return null;
      }

      if (_lastRx == null || _lastTx == null) {
        _lastRx = rx;
        _lastTx = tx;
        return const TrafficDelta(rxBytes: 0, txBytes: 0);
      }

      final deltaRx = rx >= _lastRx! ? rx - _lastRx! : 0;
      final deltaTx = tx >= _lastTx! ? tx - _lastTx! : 0;
      _lastRx = rx;
      _lastTx = tx;
      return TrafficDelta(rxBytes: deltaRx, txBytes: deltaTx);
    } on MissingPluginException {
      _nativeUnavailable = true;
      return null;
    } on PlatformException {
      _nativeUnavailable = true;
      return null;
    }
  }
}
