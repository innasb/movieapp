import 'dart:async';
import 'dart:js' as js;
import 'sound_presets.dart';

Timer? _ringTimer;
dynamic _audioCtx;

js.JsObject? _getAudioContext() {
  final ctor = js.context['AudioContext'] ?? js.context['webkitAudioContext'];
  if (ctor == null) return null;
  _audioCtx ??= js.JsObject(ctor as js.JsFunction);
  final ctx = _audioCtx as js.JsObject;
  if (ctx['state'] == 'suspended') {
    ctx.callMethod('resume');
  }
  return ctx;
}

void _scheduleNotes(
  List<({double freq, double offset, double dur, double gain, String type})>
      notes,
) {
  try {
    final ctx = _getAudioContext();
    if (ctx == null) return;
    final now = (ctx['currentTime'] as num).toDouble();
    for (final n in notes) {
      final start = now + n.offset;
      final osc = ctx.callMethod('createOscillator') as js.JsObject;
      final gain = ctx.callMethod('createGain') as js.JsObject;
      osc['type'] = n.type;
      (osc['frequency'] as js.JsObject)
          .callMethod('setValueAtTime', [n.freq, start]);

      final gParam = gain['gain'] as js.JsObject;
      gParam.callMethod('setValueAtTime', [0.0001, start]);
      gParam.callMethod(
          'exponentialRampToValueAtTime', [n.gain, start + 0.03]);
      gParam.callMethod(
          'exponentialRampToValueAtTime', [0.0001, start + n.dur]);

      osc.callMethod('connect', [gain]);
      gain.callMethod('connect', [ctx['destination']]);
      osc.callMethod('start', [start]);
      osc.callMethod('stop', [start + n.dur + 0.02]);
    }
  } catch (_) {
    // Browser may block Web Audio before first user gesture; ignore silently.
  }
}

void _playCallPulse(CallRingtone preset) {
  switch (preset) {
    case CallRingtone.classic:
      _scheduleNotes([
        (freq: 440, offset: 0.0, dur: 0.85, gain: 0.08, type: 'sine'),
        (freq: 480, offset: 0.0, dur: 0.85, gain: 0.08, type: 'sine'),
      ]);
      break;
    case CallRingtone.chime:
      _scheduleNotes([
        (freq: 523.25, offset: 0.0, dur: 0.25, gain: 0.09, type: 'sine'),
        (freq: 659.25, offset: 0.14, dur: 0.28, gain: 0.09, type: 'sine'),
        (freq: 783.99, offset: 0.28, dur: 0.45, gain: 0.09, type: 'sine'),
      ]);
      break;
    case CallRingtone.pulse:
      _scheduleNotes([
        (freq: 600, offset: 0.0, dur: 0.16, gain: 0.09, type: 'triangle'),
        (freq: 800, offset: 0.20, dur: 0.16, gain: 0.09, type: 'triangle'),
        (freq: 600, offset: 0.48, dur: 0.16, gain: 0.09, type: 'triangle'),
        (freq: 800, offset: 0.68, dur: 0.16, gain: 0.09, type: 'triangle'),
      ]);
      break;
    case CallRingtone.retro:
      _scheduleNotes([
        (freq: 880, offset: 0.0, dur: 0.18, gain: 0.07, type: 'sine'),
        (freq: 1108.73, offset: 0.12, dur: 0.22, gain: 0.07, type: 'sine'),
        (freq: 880, offset: 0.36, dur: 0.18, gain: 0.07, type: 'sine'),
        (freq: 1108.73, offset: 0.48, dur: 0.26, gain: 0.07, type: 'sine'),
      ]);
      break;
    case CallRingtone.silent:
      break;
  }
}

void startRingtone([CallRingtone? preset]) {
  stopRingtone();
  final active = preset ?? SoundPreferences.callRingtone;
  if (active == CallRingtone.silent) return;
  _playCallPulse(active);
  _ringTimer = Timer.periodic(const Duration(milliseconds: 2000), (_) {
    _playCallPulse(active);
  });
}

void stopRingtone() {
  _ringTimer?.cancel();
  _ringTimer = null;
}

void previewCallRingtone(CallRingtone preset) {
  stopRingtone();
  if (preset != CallRingtone.silent) {
    _playCallPulse(preset);
  }
}

/// Play a short chime when a chat message arrives on Web.
void playMessageSound([MessageSound? preset]) {
  final active = preset ?? SoundPreferences.messageSound;
  switch (active) {
    case MessageSound.chime:
      _scheduleNotes([
        (freq: 660, offset: 0.0, dur: 0.12, gain: 0.10, type: 'sine'),
        (freq: 880, offset: 0.09, dur: 0.18, gain: 0.10, type: 'sine'),
      ]);
      break;
    case MessageSound.pop:
      _scheduleNotes([
        (freq: 520, offset: 0.0, dur: 0.07, gain: 0.11, type: 'triangle'),
        (freq: 780, offset: 0.05, dur: 0.10, gain: 0.10, type: 'sine'),
      ]);
      break;
    case MessageSound.ding:
      _scheduleNotes([
        (freq: 987.77, offset: 0.0, dur: 0.26, gain: 0.09, type: 'sine'),
      ]);
      break;
    case MessageSound.doubleTap:
      _scheduleNotes([
        (freq: 700, offset: 0.0, dur: 0.08, gain: 0.10, type: 'sine'),
        (freq: 700, offset: 0.11, dur: 0.09, gain: 0.10, type: 'sine'),
      ]);
      break;
    case MessageSound.silent:
      break;
  }
}

void previewMessageSound(MessageSound preset) => playMessageSound(preset);

void _scheduleSweepNotes(
  List<
    ({
      double freq,
      double? freqEnd,
      double offset,
      double dur,
      double gain,
      String type,
    })
  >
  notes,
) {
  try {
    final ctx = _getAudioContext();
    if (ctx == null) return;
    final now = (ctx['currentTime'] as num).toDouble();
    for (final n in notes) {
      final start = now + n.offset;
      final osc = ctx.callMethod('createOscillator') as js.JsObject;
      final gain = ctx.callMethod('createGain') as js.JsObject;
      osc['type'] = n.type;
      final freqParam = osc['frequency'] as js.JsObject;
      freqParam.callMethod('setValueAtTime', [n.freq, start]);
      if (n.freqEnd != null) {
        freqParam.callMethod('exponentialRampToValueAtTime', [
          n.freqEnd!,
          start + n.dur,
        ]);
      }

      final gParam = gain['gain'] as js.JsObject;
      gParam.callMethod('setValueAtTime', [0.0001, start]);
      gParam.callMethod('exponentialRampToValueAtTime', [
        n.gain,
        start + 0.015,
      ]);
      gParam.callMethod('exponentialRampToValueAtTime', [
        0.0001,
        start + n.dur,
      ]);

      osc.callMethod('connect', [gain]);
      gain.callMethod('connect', [ctx['destination']]);
      osc.callMethod('start', [start]);
      osc.callMethod('stop', [start + n.dur + 0.02]);
    }
  } catch (_) {}
}

void playReactionSound(String emoji) {
  switch (emoji) {
    case '❤️':
      // Warm heartbeat + gentle love chime
      _scheduleSweepNotes([
        (freq: 120, freqEnd: 70, offset: 0.0, dur: 0.09, gain: 0.14, type: 'sine'),
        (freq: 135, freqEnd: 75, offset: 0.12, dur: 0.10, gain: 0.15, type: 'sine'),
        (freq: 523.25, freqEnd: null, offset: 0.14, dur: 0.24, gain: 0.08, type: 'sine'),
        (freq: 659.25, freqEnd: null, offset: 0.20, dur: 0.22, gain: 0.08, type: 'sine'),
      ]);
      break;
    case '😂':
      // Playful bouncing "ha-ha-ha-ha!" giggle
      _scheduleSweepNotes([
        (freq: 500, freqEnd: 660, offset: 0.00, dur: 0.06, gain: 0.10, type: 'sine'),
        (freq: 540, freqEnd: 700, offset: 0.08, dur: 0.06, gain: 0.10, type: 'sine'),
        (freq: 580, freqEnd: 750, offset: 0.16, dur: 0.06, gain: 0.10, type: 'sine'),
        (freq: 620, freqEnd: 820, offset: 0.24, dur: 0.09, gain: 0.11, type: 'sine'),
      ]);
      break;
    case '🔥':
      // Energetic rising power whoosh
      _scheduleSweepNotes([
        (freq: 220, freqEnd: 920, offset: 0.0, dur: 0.28, gain: 0.11, type: 'triangle'),
      ]);
      break;
    case '😱':
      // Dramatic rising gasp / shock sweep
      _scheduleSweepNotes([
        (freq: 300, freqEnd: 1180, offset: 0.0, dur: 0.24, gain: 0.11, type: 'sine'),
        (freq: 1180, freqEnd: 1050, offset: 0.24, dur: 0.10, gain: 0.08, type: 'sine'),
      ]);
      break;
    case '😭':
      // Sad descending "wah-wah-waaah" sob
      _scheduleSweepNotes([
        (freq: 520, freqEnd: 430, offset: 0.00, dur: 0.12, gain: 0.09, type: 'sine'),
        (freq: 450, freqEnd: 350, offset: 0.14, dur: 0.13, gain: 0.09, type: 'sine'),
        (freq: 380, freqEnd: 230, offset: 0.29, dur: 0.21, gain: 0.10, type: 'sine'),
      ]);
      break;
    case '🍿':
    default:
      // Crisp popcorn "pop-pop-pop!"
      _scheduleSweepNotes([
        (freq: 440, freqEnd: 960, offset: 0.00, dur: 0.055, gain: 0.11, type: 'triangle'),
        (freq: 520, freqEnd: 1100, offset: 0.09, dur: 0.055, gain: 0.12, type: 'triangle'),
        (freq: 480, freqEnd: 1020, offset: 0.18, dur: 0.065, gain: 0.10, type: 'triangle'),
      ]);
      break;
  }
}
