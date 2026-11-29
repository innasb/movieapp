import 'dart:async';
import 'dart:js' as js;

Timer? _ringTimer;
dynamic _audioCtx;

void _playPulse() {
  try {
    final ctor = js.context['AudioContext'] ?? js.context['webkitAudioContext'];
    if (ctor == null) return;
    _audioCtx ??= js.JsObject(ctor as js.JsFunction);
    final ctx = _audioCtx as js.JsObject;
    if (ctx['state'] == 'suspended') {
      ctx.callMethod('resume');
    }
    final now = (ctx['currentTime'] as num).toDouble();

    for (final freq in [440, 480]) {
      final osc = ctx.callMethod('createOscillator') as js.JsObject;
      final gain = ctx.callMethod('createGain') as js.JsObject;
      osc['type'] = 'sine';
      (osc['frequency'] as js.JsObject).callMethod('setValueAtTime', [freq, now]);

      final gParam = gain['gain'] as js.JsObject;
      gParam.callMethod('setValueAtTime', [0.0001, now]);
      gParam.callMethod('exponentialRampToValueAtTime', [0.08, now + 0.05]);
      gParam.callMethod('exponentialRampToValueAtTime', [0.0001, now + 0.85]);

      osc.callMethod('connect', [gain]);
      gain.callMethod('connect', [ctx['destination']]);
      osc.callMethod('start', [now]);
      osc.callMethod('stop', [now + 0.9]);
    }
  } catch (_) {
    // Browser may block Web Audio before first user gesture; ignore silently.
  }
}

void startRingtone() {
  stopRingtone();
  _playPulse();
  _ringTimer = Timer.periodic(const Duration(milliseconds: 2000), (_) {
    _playPulse();
  });
}

void stopRingtone() {
  _ringTimer?.cancel();
  _ringTimer = null;
}
