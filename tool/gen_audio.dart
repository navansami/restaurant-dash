// Generates original placeholder sound effects and a music loop as WAV files.
// Run with: dart run tool/gen_audio.dart
//
// These are stand-ins until final audio is produced; the file names are the
// contract used by lib/audio/sfx.dart.
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const sampleRate = 22050;
final rnd = Random(7);

void main() {
  final out = Directory('assets/audio')..createSync(recursive: true);
  void save(String name, List<double> s) {
    File('${out.path}/$name.wav').writeAsBytesSync(_wav(s));
    stdout.writeln('wrote $name.wav (${(s.length / sampleRate).toStringAsFixed(2)}s)');
  }

  save('coin', _coin());
  save('pop', _pop());
  save('sizzle', _sizzle());
  save('pour', _pour());
  save('angry', _angry());
  save('ding', _ding());
  save('upgrade', _upgrade());
  save('burn', _burn());
  save('fanfare', _fanfare());
  save('nope', _nope());
  save('music_loop', _music());
}

// ---------- synthesis helpers ----------
List<double> _buf(double seconds) => List.filled((seconds * sampleRate).round(), 0.0);

double _midi(num n) => 440.0 * pow(2, (n - 69) / 12);

double _osc(String type, double phase) {
  final p = phase - phase.floorToDouble();
  switch (type) {
    case 'square':
      return p < 0.5 ? 1 : -1;
    case 'tri':
      return 1 - 4 * (p - 0.5).abs();
    case 'saw':
      return 2 * p - 1;
    default:
      return sin(2 * pi * p);
  }
}

/// Adds a note into [b] starting at [t0] seconds.
void _note(List<double> b, double t0, double dur, double freq,
    {String type = 'sine', double vol = 0.3, double attack = 0.005, double release = 0.08, double slide = 0}) {
  final start = (t0 * sampleRate).round();
  final n = ((dur + release) * sampleRate).round();
  var phase = 0.0;
  for (var i = 0; i < n && start + i < b.length; i++) {
    final t = i / sampleRate;
    final f = freq * (1 + slide * t / dur);
    phase += f / sampleRate;
    double env;
    if (t < attack) {
      env = t / attack;
    } else if (t < dur) {
      env = 1.0 - 0.35 * (t - attack) / dur;
    } else {
      env = 0.65 * (1 - (t - dur) / release);
    }
    b[start + i] += _osc(type, phase) * vol * max(0, env);
  }
}

void _noise(List<double> b, double t0, double dur, {double vol = 0.3, double lp = 0.3, double Function(double)? env}) {
  final start = (t0 * sampleRate).round();
  final n = (dur * sampleRate).round();
  var y = 0.0;
  for (var i = 0; i < n && start + i < b.length; i++) {
    final t = i / n;
    y += lp * ((rnd.nextDouble() * 2 - 1) - y);
    b[start + i] += y * vol * (env?.call(t) ?? (1 - t));
  }
}

// ---------- sound effects ----------
List<double> _coin() {
  final b = _buf(0.45);
  _note(b, 0, 0.06, _midi(83), type: 'square', vol: 0.18);
  _note(b, 0.06, 0.25, _midi(88), type: 'square', vol: 0.18, release: 0.12);
  return b;
}

List<double> _pop() {
  final b = _buf(0.15);
  _note(b, 0, 0.08, 900, vol: 0.45, slide: -0.6, release: 0.04);
  return b;
}

List<double> _sizzle() {
  final b = _buf(0.7);
  _noise(b, 0, 0.7, vol: 0.35, lp: 0.9, env: (t) => (t < 0.1 ? t * 10 : 1) * (1 - t) * (0.6 + 0.4 * rnd.nextDouble()));
  return b;
}

List<double> _pour() {
  final b = _buf(0.6);
  _noise(b, 0, 0.6, vol: 0.25, lp: 0.15, env: (t) => sin(pi * t));
  for (var i = 0; i < 6; i++) {
    _note(b, 0.05 + i * 0.08, 0.04, 500 + rnd.nextInt(500).toDouble(), vol: 0.12, slide: 0.8, release: 0.02);
  }
  return b;
}

List<double> _angry() {
  final b = _buf(0.5);
  _note(b, 0, 0.18, 220, type: 'saw', vol: 0.18, slide: -0.1);
  _note(b, 0.2, 0.22, 175, type: 'saw', vol: 0.18, slide: -0.15);
  return b;
}

List<double> _ding() {
  final b = _buf(0.7);
  _note(b, 0, 0.05, 1320, vol: 0.22, release: 0.6);
  _note(b, 0, 0.05, 2640, vol: 0.07, release: 0.4);
  return b;
}

List<double> _upgrade() {
  final b = _buf(0.7);
  final notes = [72, 76, 79, 84];
  for (var i = 0; i < notes.length; i++) {
    _note(b, i * 0.08, 0.1, _midi(notes[i]), type: 'square', vol: 0.14, release: i == 3 ? 0.3 : 0.05);
  }
  return b;
}

List<double> _burn() {
  final b = _buf(0.6);
  _noise(b, 0, 0.6, vol: 0.4, lp: 0.08);
  _note(b, 0, 0.3, 160, type: 'tri', vol: 0.2, slide: -0.4);
  return b;
}

List<double> _nope() {
  final b = _buf(0.25);
  _note(b, 0, 0.07, 330, type: 'square', vol: 0.12);
  _note(b, 0.09, 0.09, 262, type: 'square', vol: 0.12);
  return b;
}

List<double> _fanfare() {
  final b = _buf(2.2);
  final seq = [
    [0.0, 0.12, 67], [0.14, 0.12, 72], [0.28, 0.12, 76], [0.42, 0.3, 79],
    [0.76, 0.12, 76], [0.9, 0.9, 84],
  ];
  for (final s in seq) {
    _note(b, s[0].toDouble(), s[1].toDouble(), _midi(s[2]), type: 'square', vol: 0.13, release: 0.15);
    _note(b, s[0].toDouble(), s[1].toDouble(), _midi(s[2] - 12), type: 'tri', vol: 0.18, release: 0.15);
  }
  for (final n in [60, 64, 67]) {
    _note(b, 0.9, 0.9, _midi(n), type: 'tri', vol: 0.1, release: 0.4);
  }
  return b;
}

// ---------- music: upbeat, jazzy kitchen loop (original composition) ----------
List<double> _music() {
  const bpm = 118.0;
  const beat = 60 / bpm;
  const bars = 8;
  final b = _buf(bars * 4 * beat);
  // Chord roots per bar (C major, swing feel): C  Am  F  G  C  A7  Dm  G7
  const roots = [48, 45, 41, 43, 48, 45, 50, 43];
  const chords = [
    [60, 64, 67], [57, 60, 64], [57, 60, 65], [59, 62, 67],
    [60, 64, 67], [57, 61, 64], [57, 62, 65], [59, 62, 65],
  ];
  // Walking bass: root, 5th, octave, approach.
  for (var bar = 0; bar < bars; bar++) {
    final r = roots[bar];
    final next = roots[(bar + 1) % bars];
    final walk = [r, r + 7, r + 12, next + 1];
    for (var i = 0; i < 4; i++) {
      _note(b, (bar * 4 + i) * beat, beat * 0.8, _midi(walk[i]), type: 'tri', vol: 0.32, release: 0.04);
    }
    // Off-beat chord stabs (beats 2 and 4, swung).
    for (final at in [1.0, 3.0, 3.66]) {
      for (final n in chords[bar]) {
        _note(b, (bar * 4 + at) * beat, beat * 0.25, _midi(n), type: 'square', vol: 0.035, release: 0.05);
      }
    }
    // Hi-hat swing ticks and a soft kick on 1 and 3.
    for (var i = 0; i < 4; i++) {
      _noise(b, (bar * 4 + i) * beat, 0.03, vol: 0.08, lp: 0.95);
      _noise(b, (bar * 4 + i + 0.66) * beat, 0.025, vol: 0.05, lp: 0.95);
    }
    for (final at in [0.0, 2.0]) {
      _note(b, (bar * 4 + at) * beat, 0.08, 110, vol: 0.35, slide: -0.6, release: 0.03);
    }
  }
  // Melody (beats, length, midi).
  const mel = [
    [0, 0.66, 76], [0.66, 0.34, 77], [1, 1, 79], [2.66, 0.34, 76], [3, 1, 72],
    [4, 0.66, 72], [4.66, 0.34, 74], [5, 1, 76], [6.66, 1.34, 69],
    [8, 0.66, 77], [8.66, 0.34, 76], [9, 1, 74], [10.66, 0.34, 72], [11, 1, 69],
    [12, 0.66, 71], [12.66, 0.34, 72], [13, 1, 74], [14, 2, 79],
    [16, 0.66, 76], [16.66, 0.34, 77], [17, 1, 79], [18.66, 0.34, 81], [19, 1, 84],
    [20, 0.66, 81], [20.66, 0.34, 79], [21, 1, 76], [22.66, 1.34, 73],
    [24, 0.66, 74], [24.66, 0.34, 77], [25, 1, 81], [26.66, 0.34, 79], [27, 1, 77],
    [28, 0.66, 74], [28.66, 0.34, 71], [29, 1, 67], [30, 2, 72],
  ];
  for (final m in mel) {
    _note(b, m[0] * beat, m[1] * beat * 0.9, _midi(m[2]), type: 'square', vol: 0.07, release: 0.06);
    _note(b, m[0] * beat, m[1] * beat * 0.9, _midi(m[2]) * 1.003, type: 'tri', vol: 0.09, release: 0.06);
  }
  return b;
}

// ---------- WAV encoding ----------
Uint8List _wav(List<double> samples) {
  var peak = 0.0;
  for (final s in samples) {
    peak = max(peak, s.abs());
  }
  final gain = peak > 0.95 ? 0.95 / peak : 1.0;
  final data = ByteData(44 + samples.length * 2);
  void str(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  data.setUint32(4, 36 + samples.length * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, sampleRate, Endian.little);
  data.setUint32(28, sampleRate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  str(36, 'data');
  data.setUint32(40, samples.length * 2, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(44 + i * 2, (samples[i] * gain * 32767).round().clamp(-32768, 32767), Endian.little);
  }
  return data.buffer.asUint8List();
}
