import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';

/// The short tones the app plays for incoming updates, matching the web app.
enum AlertTone { message, mention, notification, success, alarm, party }

enum _Wave { sine, triangle, square }

typedef _Note = ({double at, double freq, double dur, double gain, _Wave wave});

_Note _n(
  double at,
  double freq,
  double dur, {
  double gain = .16,
  _Wave wave = _Wave.sine,
}) => (at: at, freq: freq, dur: dur, gain: gain, wave: wave);

/// Renders alert tones on the device and plays them, so no audio files ship
/// with the app. Each tone is synthesised once and cached as WAV bytes.
class AlertToneService {
  AlertToneService._();
  static final instance = AlertToneService._();

  static const _rate = 22050;

  /// Phone speakers are quieter than the desktop ones the web levels suit.
  static const _boost = 3.0;

  static const _t = _Wave.triangle;
  static final _tones = <AlertTone, List<_Note>>{
    AlertTone.message: [_n(0, 880, .16), _n(.11, 1318.5, .26)],
    AlertTone.mention: [
      _n(0, 987.8, .14),
      _n(.1, 1318.5, .14),
      _n(.2, 1760, .32),
    ],
    AlertTone.notification: [
      _n(0, 1046.5, .5, gain: .22, wave: _t),
      _n(0, 2093, .3, gain: .05),
      _n(.16, 1568, .6, gain: .18, wave: _t),
    ],
    AlertTone.success: [
      _n(0, 523.3, .18, wave: _t),
      _n(.08, 659.3, .18, wave: _t),
      _n(.16, 784, .18, wave: _t),
      _n(.24, 1046.5, .45, wave: _t),
    ],
    AlertTone.alarm: [
      for (final (at, freq, dur) in const [
        (0.0, 1174.7, .17),
        (.2, 1174.7, .17),
        (.4, 1396.9, .17),
        (.6, 1760.0, .34),
      ])
        _n(at, freq, dur, gain: .3, wave: _Wave.square),
    ],
    AlertTone.party: [
      _n(0, 523.3, .12, gain: .2, wave: _t),
      _n(.09, 659.3, .12, gain: .2, wave: _t),
      _n(.18, 784, .12, gain: .2, wave: _t),
      _n(.27, 1046.5, .14, gain: .22, wave: _t),
      _n(.41, 1318.5, .5, gain: .2, wave: _t),
      _n(.41, 1567.9, .5, gain: .07),
    ],
  };

  final _cache = <AlertTone, Uint8List>{};
  AudioPlayer? _player;

  /// Plays [tone] at [volume] (0 to 1), stopping any tone still playing.
  Future<void> play(AlertTone tone, {double volume = 1}) async {
    final player = _player ??= AudioPlayer()..setReleaseMode(ReleaseMode.stop);
    final bytes = wav(tone);
    await player.stop();
    await player.play(
      BytesSource(bytes, mimeType: 'audio/wav'),
      volume: volume.clamp(0, 1),
    );
  }

  /// The WAV bytes for [tone].
  @visibleForTesting
  Uint8List wav(AlertTone tone) => _cache[tone] ??= _render(_tones[tone]!);

  /// A short vibration that goes with a tone.
  Future<void> buzz() => HapticFeedback.mediumImpact();

  static Uint8List _render(List<_Note> notes) {
    final seconds = notes.map((n) => n.at + n.dur + .05).reduce(math.max);
    final samples = Float64List((seconds * _rate).ceil());
    for (final note in notes) {
      final start = (note.at * _rate).round();
      final end = math.min(
        samples.length,
        ((note.at + note.dur + .05) * _rate).round(),
      );
      for (var i = start; i < end; i++) {
        final t = (i - start) / _rate;
        samples[i] += _wave(note.wave, note.freq * t) * _envelope(note, t);
      }
    }
    return _wav(samples);
  }

  static double _wave(_Wave wave, double cycles) {
    final phase = cycles - cycles.floorToDouble();
    return switch (wave) {
      _Wave.sine => math.sin(2 * math.pi * phase),
      _Wave.triangle => 1 - 4 * (phase - .5).abs(),
      _Wave.square => phase < .5 ? 1 : -1,
    };
  }

  /// The web's gain ramp: a 12 ms exponential attack, then an exponential
  /// fade to silence by the end of the note.
  static double _envelope(_Note note, double t) {
    const floor = 1e-4, attack = .012;
    if (t <= attack) return floor * math.pow(note.gain / floor, t / attack);
    if (t >= note.dur) return 0;
    final fade = (t - attack) / (note.dur - attack);
    return note.gain * math.pow(floor / note.gain, fade);
  }

  static Uint8List _wav(Float64List samples) {
    final data = samples.length * 2;
    final bytes = ByteData(44 + data);
    void ascii(int offset, String text) {
      for (var i = 0; i < text.length; i++) {
        bytes.setUint8(offset + i, text.codeUnitAt(i));
      }
    }

    ascii(0, 'RIFF');
    bytes.setUint32(4, 36 + data, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    bytes
      ..setUint32(16, 16, Endian.little)
      ..setUint16(20, 1, Endian.little)
      ..setUint16(22, 1, Endian.little)
      ..setUint32(24, _rate, Endian.little)
      ..setUint32(28, _rate * 2, Endian.little)
      ..setUint16(32, 2, Endian.little)
      ..setUint16(34, 16, Endian.little);
    ascii(36, 'data');
    bytes.setUint32(40, data, Endian.little);
    for (var i = 0; i < samples.length; i++) {
      final value = (samples[i] * _boost).clamp(-1.0, 1.0);
      bytes.setInt16(44 + i * 2, (value * 32767).round(), Endian.little);
    }
    return bytes.buffer.asUint8List();
  }
}
