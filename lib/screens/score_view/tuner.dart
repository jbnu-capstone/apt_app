import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

class TunerWidget extends StatelessWidget {
  const TunerWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1c1c1c),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          child: const TunerSurface(),
        ),
      ),
    );
  }
}

class TunerSurface extends StatefulWidget {
  final bool isInline;

  const TunerSurface({super.key, this.isInline = false});

  @override
  State<TunerSurface> createState() => _TunerSurfaceState();
}

class _TunerSurfaceState extends State<TunerSurface> {
  static const int _sampleRate = 44100;
  static const int _windowSize = 8192; // ≈0.19s
  static const int _historyCapacity = 140;
  static const double _graphRange = 40; // +/-40Hz

  final AudioRecorder _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _subscription;
  final Queue<double> _sampleBuffer = ListQueue<double>();
  final List<double> _history = <double>[];
  final TextEditingController _targetController = TextEditingController(text: '440.0');

  double _targetFrequency = 440.0;
  double _currentFrequency = 0;
  String _currentNote = '--';
  bool _isListening = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startListening();
  }

  @override
  void dispose() {
    _stopListening();
    _targetController.dispose();
    super.dispose();
  }

  Future<void> _startListening() async {
    if (_isListening) return;
    final status = await Permission.microphone.request();
    if (!status.isGranted) {
      setState(() => _error = '마이크 권한이 필요합니다.');
      return;
    }

    try {
      final stream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: _sampleRate,
          numChannels: 1,
        ),
      );

      _subscription = stream.listen(
        _handleAudioChunk,
        onError: (Object error) {
          setState(() => _error = '오디오 스트림 오류: $error');
        },
        cancelOnError: true,
      );

      setState(() {
        _isListening = true;
        _error = null;
      });
    } catch (e) {
      setState(() => _error = '녹음을 시작할 수 없습니다: $e');
    }
  }

  Future<void> _stopListening() async {
    await _subscription?.cancel();
    await _recorder.stop();
    _subscription = null;
    _sampleBuffer.clear();
    setState(() {
      _isListening = false;
    });
  }

  void _handleAudioChunk(Uint8List bytes) {
    final samples = _pcm16ToDouble(bytes);
    for (final sample in samples) {
      _sampleBuffer.addLast(sample);
    }

    while (_sampleBuffer.length >= _windowSize) {
      final window = _drainWindow();
      if (window == null) break;
      final freq = _estimateFrequency(window);
      if (freq > 0 && freq.isFinite) {
        _updateFrequency(freq);
      }
    }
  }

  List<double> _pcm16ToDouble(Uint8List bytes) {
    final List<double> samples = List<double>.filled(bytes.length ~/ 2, 0);
    for (int i = 0, j = 0; i < bytes.length - 1; i += 2, j++) {
      int sample = bytes[i] | (bytes[i + 1] << 8);
      if (sample > 32767) sample -= 65536;
      samples[j] = sample / 32768.0;
    }
    return samples;
  }

  List<double>? _drainWindow() {
    if (_sampleBuffer.length < _windowSize) return null;
    final List<double> window = List<double>.filled(_windowSize, 0);
    for (int i = 0; i < _windowSize; i++) {
      window[i] = _sampleBuffer.removeFirst();
    }
    return window;
  }

  double _estimateFrequency(List<double> samples) {
    if (samples.isEmpty) return -1;

    // Apply Hann window
    final windowed = List<double>.generate(samples.length, (i) {
      final w = 0.5 * (1 - math.cos(2 * math.pi * i / (samples.length - 1)));
      return samples[i] * w;
    });

    final spectrum = _fft(windowed);
    final int maxIndex = spectrum.length ~/ 2;
    final int minBin = (50 * samples.length / _sampleRate).round().clamp(1, maxIndex);
    final int maxBin = (2000 * samples.length / _sampleRate).round().clamp(1, maxIndex);

    double bestMagnitude = 0;
    int bestBin = -1;

    for (int i = minBin; i <= maxBin; i++) {
      final magnitude = spectrum[i].magnitude;
      if (magnitude > bestMagnitude) {
        bestMagnitude = magnitude;
        bestBin = i;
      }
    }

    if (bestBin <= 0) return -1;
    return bestBin * _sampleRate / samples.length;
  }

  void _updateFrequency(double freq) {
    final diff = freq - _targetFrequency;
    setState(() {
      _currentFrequency = freq;
      _currentNote = _noteFromFrequency(freq);
      _history.add(diff);
      if (_history.length > _historyCapacity) {
        _history.removeRange(0, _history.length - _historyCapacity);
      }
    });
  }

  String _noteFromFrequency(double freq) {
    if (freq <= 0) return '--';
    final List<String> names = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
    final double semitone = 12 * (math.log(freq / 440) / math.ln2);
    int index = (semitone.round() + 9) % 12;
    if (index < 0) index += 12;
    return names[index];
  }

  void _onTargetChanged(String value) {
    final parsed = double.tryParse(value);
    if (parsed == null || parsed <= 0) {
      _targetController.text = _targetFrequency.toStringAsFixed(1);
      _targetController.selection = TextSelection.fromPosition(
        TextPosition(offset: _targetController.text.length),
      );
      return;
    }
    setState(() {
      _targetFrequency = parsed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final diff = _currentFrequency - _targetFrequency;
    final compact = widget.isInline;

    final body = SizedBox(
      height: compact ? 60 : 260,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _NoteDisplay(
            note: _currentNote,
            frequency: _currentFrequency,
            compact: compact,
          ),
          SizedBox(width: compact ? 8 : 32),
          Expanded(
            child: SizedBox(
              height: compact ? 50 : 220,
              child: TunerGraph(
                history: _history,
                range: _graphRange,
              ),
            ),
          ),
          SizedBox(width: compact ? 8 : 32),
          _TargetPanel(
            controller: _targetController,
            onSubmitted: _onTargetChanged,
            currentFrequency: _currentFrequency,
            compact: compact,
          ),
        ],
      ),
    );

    if (compact) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF222222),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        child: body,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tuner',
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: 18,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 32),
        Flexible(
          child: Align(
            alignment: Alignment.centerLeft,
            child: body,
          ),
        ),
        const SizedBox(height: 32),
        Row(
          children: [
            ElevatedButton.icon(
              onPressed: _isListening ? _stopListening : _startListening,
              icon: Icon(_isListening ? Icons.stop : Icons.mic),
              label: Text(_isListening ? '중지' : '시작'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _isListening ? Colors.redAccent : Colors.blueAccent,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
            const SizedBox(width: 16),
            Text(
              diff.isNaN ? '--' : '${diff >= 0 ? '+' : ''}${diff.toStringAsFixed(1)} Hz',
              style: TextStyle(
                color: diff.abs() < 2 ? Colors.greenAccent : Colors.amberAccent,
                fontSize: 18,
                fontFamily: 'monospace',
              ),
            ),
            const Spacer(),
            if (_error != null)
              Text(
                _error!,
                style: const TextStyle(color: Colors.redAccent),
              ),
          ],
        ),
      ],
    );
  }
}

class _NoteDisplay extends StatelessWidget {
  final String note;
  final double frequency;
  final bool compact;

  const _NoteDisplay({
    required this.note,
    required this.frequency,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          note,
          style: TextStyle(
            color: Colors.white,
            fontSize: compact ? 32 : 96,
            fontWeight: FontWeight.bold,
            letterSpacing: compact ? -1 : -6,
          ),
        ),
        Container(
          width: compact ? 24 : 48,
          height: compact ? 2 : 5,
          decoration: BoxDecoration(
            color: Colors.blueAccent,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        SizedBox(height: compact ? 4 : 16),
        Text(
          '${frequency == 0 ? '--' : frequency.toStringAsFixed(1)} Hz',
          style: TextStyle(
            color: Colors.white70,
            fontSize: compact ? 11 : 24,
          ),
        ),
      ],
    );
  }
}

class _TargetPanel extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onSubmitted;
  final double currentFrequency;
  final bool compact;

  const _TargetPanel({
    required this.controller,
    required this.onSubmitted,
    required this.currentFrequency,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (!compact) ...[
          Text(
            '${currentFrequency == 0 ? '--' : currentFrequency.toStringAsFixed(1)} Hz',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 48,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
        ],
        SizedBox(
          width: compact ? 90 : 160,
          child: TextField(
            controller: controller,
            textAlign: TextAlign.right,
            style: TextStyle(color: Colors.white, fontSize: compact ? 14 : 28),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Target',
              labelStyle: TextStyle(color: Colors.grey[400], fontSize: compact ? 10 : 14),
              filled: true,
              fillColor: const Color(0xFF2a2a2a),
              isDense: compact,
              contentPadding: compact ? const EdgeInsets.symmetric(horizontal: 8, vertical: 8) : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.white24, width: compact ? 1 : 2),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Colors.blueAccent),
              ),
            ),
            onSubmitted: onSubmitted,
          ),
        ),
        if (compact)
          const SizedBox(height: 2),
        if (compact)
          Text(
            '${currentFrequency == 0 ? '--' : currentFrequency.toStringAsFixed(1)} Hz',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 10,
            ),
          ),
      ],
    );
  }
}

class TunerGraph extends StatelessWidget {
  final List<double> history;
  final double range;

  const TunerGraph({
    super.key,
    required this.history,
    required this.range,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF121212),
        borderRadius: BorderRadius.circular(16),
      ),
      child: CustomPaint(
        painter: _TunerGraphPainter(history: history, range: range),
      ),
    );
  }
}

class _TunerGraphPainter extends CustomPainter {
  final List<double> history;
  final double range;

  const _TunerGraphPainter({
    required this.history,
    required this.range,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centerY = size.height / 2;
    final linePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2;

    canvas.drawLine(Offset(0, centerY), Offset(size.width, centerY), linePaint);

    if (history.isEmpty) return;

    final path = Path();
    final diffStep = history.length > 1 ? size.width / (history.length - 1) : size.width;

    for (int i = 0; i < history.length; i++) {
      final idx = history.length - 1 - i;
      final double value = history[idx];
      final double x = size.width - i * diffStep;
      double normalized = (value / range) * (size.height / 2);
      normalized = normalized.clamp(-size.height / 2, size.height / 2);
      final double y = centerY - normalized;

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final pathPaint = Paint()
      ..color = Colors.grey[400]!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    canvas.drawPath(path, pathPaint);

    // Latest point indicator
    final lastValue = history.last;
    double normalized = (lastValue / range) * (size.height / 2);
    normalized = normalized.clamp(-size.height / 2, size.height / 2);
    final double dotY = centerY - normalized;

    canvas.drawCircle(
      Offset(size.width, dotY),
      6,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _TunerGraphPainter oldDelegate) {
    return oldDelegate.history != history;
  }
}

class _Complex {
  final double r;
  final double i;

  const _Complex(this.r, this.i);

  _Complex operator +(covariant _Complex other) => _Complex(r + other.r, i + other.i);
  _Complex operator -(covariant _Complex other) => _Complex(r - other.r, i - other.i);
  _Complex operator *(covariant _Complex other) =>
      _Complex(r * other.r - i * other.i, r * other.i + i * other.r);

  double get magnitude => math.sqrt(r * r + i * i);
}

List<_Complex> _fft(List<double> samples) {
  final int n = samples.length;
  final List<_Complex> data = List<_Complex>.generate(n, (i) => _Complex(samples[i], 0));

  // Bit reversal
  int j = 0;
  for (int i = 1; i < n; i++) {
    int bit = n >> 1;
    while ((j & bit) != 0) {
      j ^= bit;
      bit >>= 1;
    }
    j ^= bit;
    if (i < j) {
      final temp = data[i];
      data[i] = data[j];
      data[j] = temp;
    }
  }

  for (int len = 2; len <= n; len <<= 1) {
    final double angle = -2 * math.pi / len;
    final _Complex wLen = _Complex(math.cos(angle), math.sin(angle));
    for (int i = 0; i < n; i += len) {
      _Complex w = const _Complex(1, 0);
      for (int k = 0; k < len ~/ 2; k++) {
        final _Complex u = data[i + k];
        final _Complex v = data[i + k + len ~/ 2] * w;
        data[i + k] = u + v;
        data[i + k + len ~/ 2] = u - v;
        w = w * wLen;
      }
    }
  }

  return data;
}