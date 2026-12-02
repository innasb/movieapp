import 'dart:math' as math;
import 'dart:typed_data';
import 'sound_presets.dart';

/// Pure-Dart 16-bit mono PCM WAV synthesizer for custom call ringtones
/// and message notification sounds on mobile/desktop platforms.
class WavSynthesizer {
  WavSynthesizer._();

  static const int _sampleRate = 22050;

  static Uint8List? buildCallRingtoneWav(CallRingtone preset) {
    switch (preset) {
      case CallRingtone.classic:
        // Two-second cycle: 0.85s dual-tone ring + 1.15s silence
        return _renderNotes(
          totalDurationSec: 2.0,
          notes: const [
            _Note(freq: 440, offset: 0.0, dur: 0.85, gain: 0.28),
            _Note(freq: 480, offset: 0.0, dur: 0.85, gain: 0.28),
          ],
        );
      case CallRingtone.chime:
        return _renderNotes(
          totalDurationSec: 2.0,
          notes: const [
            _Note(freq: 523.25, offset: 0.0, dur: 0.25, gain: 0.34),
            _Note(freq: 659.25, offset: 0.14, dur: 0.28, gain: 0.34),
            _Note(freq: 783.99, offset: 0.28, dur: 0.45, gain: 0.34),
          ],
        );
      case CallRingtone.pulse:
        return _renderNotes(
          totalDurationSec: 2.0,
          notes: const [
            _Note(freq: 600, offset: 0.0, dur: 0.16, gain: 0.34, triangle: true),
            _Note(freq: 800, offset: 0.20, dur: 0.16, gain: 0.34, triangle: true),
            _Note(freq: 600, offset: 0.48, dur: 0.16, gain: 0.34, triangle: true),
            _Note(freq: 800, offset: 0.68, dur: 0.16, gain: 0.34, triangle: true),
          ],
        );
      case CallRingtone.retro:
        return _renderNotes(
          totalDurationSec: 2.0,
          notes: const [
            _Note(freq: 880, offset: 0.0, dur: 0.18, gain: 0.28),
            _Note(freq: 1108.73, offset: 0.12, dur: 0.22, gain: 0.28),
            _Note(freq: 880, offset: 0.36, dur: 0.18, gain: 0.28),
            _Note(freq: 1108.73, offset: 0.48, dur: 0.26, gain: 0.28),
          ],
        );
      case CallRingtone.silent:
        return null;
    }
  }

  static Uint8List? buildMessageSoundWav(MessageSound preset) {
    switch (preset) {
      case MessageSound.chime:
        return _renderNotes(
          totalDurationSec: 0.32,
          notes: const [
            _Note(freq: 660, offset: 0.0, dur: 0.12, gain: 0.38),
            _Note(freq: 880, offset: 0.09, dur: 0.18, gain: 0.38),
          ],
        );
      case MessageSound.pop:
        return _renderNotes(
          totalDurationSec: 0.20,
          notes: const [
            _Note(freq: 520, offset: 0.0, dur: 0.07, gain: 0.42, triangle: true),
            _Note(freq: 780, offset: 0.05, dur: 0.10, gain: 0.38),
          ],
        );
      case MessageSound.ding:
        return _renderNotes(
          totalDurationSec: 0.30,
          notes: const [
            _Note(freq: 987.77, offset: 0.0, dur: 0.26, gain: 0.35),
          ],
        );
      case MessageSound.doubleTap:
        return _renderNotes(
          totalDurationSec: 0.24,
          notes: const [
            _Note(freq: 700, offset: 0.0, dur: 0.08, gain: 0.38),
            _Note(freq: 700, offset: 0.11, dur: 0.09, gain: 0.38),
          ],
        );
      case MessageSound.silent:
        return null;
    }
  }

  /// Expressive feeling-based sound for each live emoji reaction.
  static Uint8List buildReactionSoundWav(String emoji) {
    switch (emoji) {
      case '❤️':
        // Warm heartbeat ("lub-dub") + gentle love chime
        return _renderNotes(
          totalDurationSec: 0.45,
          notes: const [
            _Note(freq: 120, freqEnd: 70, offset: 0.0, dur: 0.09, gain: 0.45),
            _Note(freq: 135, freqEnd: 75, offset: 0.12, dur: 0.10, gain: 0.48),
            _Note(freq: 523.25, offset: 0.14, dur: 0.24, gain: 0.24),
            _Note(freq: 659.25, offset: 0.20, dur: 0.22, gain: 0.24),
          ],
        );
      case '😂':
        // Playful bouncing "ha-ha-ha-ha!" giggle
        return _renderNotes(
          totalDurationSec: 0.36,
          notes: const [
            _Note(freq: 500, freqEnd: 660, offset: 0.00, dur: 0.06, gain: 0.36),
            _Note(freq: 540, freqEnd: 700, offset: 0.08, dur: 0.06, gain: 0.36),
            _Note(freq: 580, freqEnd: 750, offset: 0.16, dur: 0.06, gain: 0.36),
            _Note(freq: 620, freqEnd: 820, offset: 0.24, dur: 0.09, gain: 0.38),
          ],
        );
      case '🔥':
        // Energetic fire crackle + rising power whoosh
        return _renderNotes(
          totalDurationSec: 0.34,
          notes: const [
            _Note(freq: 220, freqEnd: 920, offset: 0.0, dur: 0.28, gain: 0.34, triangle: true),
            _Note(freq: 1400, freqEnd: 600, offset: 0.04, dur: 0.05, gain: 0.20, noise: true),
            _Note(freq: 1800, freqEnd: 800, offset: 0.12, dur: 0.06, gain: 0.18, noise: true),
          ],
        );
      case '😱':
        // Dramatic rising gasp / shock sweep
        return _renderNotes(
          totalDurationSec: 0.36,
          notes: const [
            _Note(freq: 300, freqEnd: 1180, offset: 0.0, dur: 0.24, gain: 0.38),
            _Note(freq: 1180, freqEnd: 1050, offset: 0.24, dur: 0.10, gain: 0.28),
          ],
        );
      case '😭':
        // Sad descending "wah-wah-waaah" sob
        return _renderNotes(
          totalDurationSec: 0.52,
          notes: const [
            _Note(freq: 520, freqEnd: 430, offset: 0.00, dur: 0.12, gain: 0.32),
            _Note(freq: 450, freqEnd: 350, offset: 0.14, dur: 0.13, gain: 0.32),
            _Note(freq: 380, freqEnd: 230, offset: 0.29, dur: 0.21, gain: 0.34),
          ],
        );
      case '🍿':
      default:
        // Crisp popcorn "pop-pop-pop!"
        return _renderNotes(
          totalDurationSec: 0.30,
          notes: const [
            _Note(freq: 440, freqEnd: 960, offset: 0.00, dur: 0.055, gain: 0.40, triangle: true),
            _Note(freq: 520, freqEnd: 1100, offset: 0.09, dur: 0.055, gain: 0.42, triangle: true),
            _Note(freq: 480, freqEnd: 1020, offset: 0.18, dur: 0.065, gain: 0.38, triangle: true),
          ],
        );
    }
  }

  static Uint8List _renderNotes({
    required double totalDurationSec,
    required List<_Note> notes,
  }) {
    final totalSamples = (_sampleRate * totalDurationSec).round();
    final mix = Float64List(totalSamples);
    final rng = math.Random(42);

    for (final note in notes) {
      final startSample = (note.offset * _sampleRate).round();
      final durSamples = (note.dur * _sampleRate).round();
      final attackSamples = math.max(1, (0.015 * _sampleRate).round());
      final endFreq = note.freqEnd ?? note.freq;
      double phaseAcc = 0.0;

      for (int i = 0; i < durSamples; i++) {
        final idx = startSample + i;
        if (idx < 0 || idx >= totalSamples) continue;

        final progress = i / math.max(1, durSamples);
        final instFreq = note.freq + (endFreq - note.freq) * progress;
        phaseAcc += instFreq / _sampleRate;

        final double wave;
        if (note.noise) {
          wave = rng.nextDouble() * 2.0 - 1.0;
        } else if (note.triangle) {
          final phase = phaseAcc % 1.0;
          wave = 4.0 * (phase - 0.5).abs() - 1.0;
        } else {
          wave = math.sin(2.0 * math.pi * phaseAcc);
        }

        // Smooth attack & exponential decay envelope
        final env = i < attackSamples
            ? i / attackSamples
            : math.pow(0.01, (i - attackSamples) / math.max(1, durSamples - attackSamples)).toDouble();

        mix[idx] += wave * note.gain * env;
      }
    }

    // Encode 16-bit PCM WAV header + samples
    final dataSize = totalSamples * 2;
    final bytes = ByteData(44 + dataSize);

    // RIFF header
    _writeAscii(bytes, 0, 'RIFF');
    bytes.setUint32(4, 36 + dataSize, Endian.little);
    _writeAscii(bytes, 8, 'WAVE');

    // fmt chunk
    _writeAscii(bytes, 12, 'fmt ');
    bytes.setUint32(16, 16, Endian.little); // PCM chunk size
    bytes.setUint16(20, 1, Endian.little); // PCM format
    bytes.setUint16(22, 1, Endian.little); // Mono
    bytes.setUint32(24, _sampleRate, Endian.little);
    bytes.setUint32(28, _sampleRate * 2, Endian.little); // Byte rate
    bytes.setUint16(32, 2, Endian.little); // Block align
    bytes.setUint16(34, 16, Endian.little); // Bits per sample

    // data chunk
    _writeAscii(bytes, 36, 'data');
    bytes.setUint32(40, dataSize, Endian.little);

    for (int i = 0; i < totalSamples; i++) {
      final clamped = mix[i].clamp(-0.98, 0.98);
      bytes.setInt16(44 + i * 2, (clamped * 32767).round(), Endian.little);
    }

    return bytes.buffer.asUint8List();
  }

  static void _writeAscii(ByteData data, int offset, String value) {
    for (int i = 0; i < value.length; i++) {
      data.setUint8(offset + i, value.codeUnitAt(i));
    }
  }
}

class _Note {
  final double freq;
  final double? freqEnd;
  final double offset;
  final double dur;
  final double gain;
  final bool triangle;
  final bool noise;

  const _Note({
    required this.freq,
    this.freqEnd,
    required this.offset,
    required this.dur,
    required this.gain,
    this.triangle = false,
    this.noise = false,
  });
}
