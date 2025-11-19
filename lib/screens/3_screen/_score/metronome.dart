import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

class Metronome extends StatefulWidget {
  final int initialBpm;
  final int minBpm;
  final int maxBpm;
  final ValueChanged<int>? onBpmChanged;

  const Metronome({
    super.key,
    this.initialBpm = 120,
    this.minBpm = 40,
    this.maxBpm = 240,
    this.onBpmChanged,
  });

  @override
  State<Metronome> createState() => _MetronomeState();
}

class _MetronomeState extends State<Metronome> {
  late int _bpm;
  Timer? _timer;
  bool _isPlaying = false;
  late final TextEditingController _controller;
  late final AudioPlayer _player;
  final AssetSource _tickSource = AssetSource('sounds/metronome.mp3');

  @override
  void initState() {
    super.initState();
    _bpm = widget.initialBpm.clamp(widget.minBpm, widget.maxBpm);
    _controller = TextEditingController(text: '$_bpm');
    _player = AudioPlayer(playerId: 'metronome');
    _player.setPlayerMode(PlayerMode.lowLatency);
  }

  @override
  void dispose() {
    _stopMetronome();
    _player.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _updateBpm(int delta) {
    final next = (_bpm + delta).clamp(widget.minBpm, widget.maxBpm);
    if (next == _bpm) return;

    setState(() => _bpm = next);
    _controller.text = '$_bpm';
    widget.onBpmChanged?.call(_bpm);

    if (_isPlaying) {
      _restartMetronome();
    }
  }

  void _handleManualInput(String value) {
    final parsed = int.tryParse(value.trim());
    if (parsed == null) {
      _controller.text = '$_bpm';
      return;
    }
    final next = parsed.clamp(widget.minBpm, widget.maxBpm);
    if (next == _bpm) {
      _controller.text = '$_bpm';
      return;
    }
    setState(() => _bpm = next);
    _controller.text = '$_bpm';
    widget.onBpmChanged?.call(_bpm);
    if (_isPlaying) {
      _restartMetronome();
    }
  }

  void _togglePlay() {
    if (_isPlaying) {
      _stopMetronome();
    } else {
      _startMetronome();
    }
  }

  void _startMetronome() {
    _timer?.cancel();
    _playClick();
    _timer = Timer.periodic(_intervalDuration(), (_) => _playClick());
    setState(() => _isPlaying = true);
  }

  void _restartMetronome() {
    if (!_isPlaying) return;
    _timer?.cancel();
    _playClick();
    _timer = Timer.periodic(_intervalDuration(), (_) => _playClick());
  }

  void _stopMetronome() {
    _timer?.cancel();
    _timer = null;
    if (_isPlaying) {
      setState(() => _isPlaying = false);
    }
  }

  Duration _intervalDuration() {
    return Duration(
      milliseconds: (60000 / _bpm).round(),
    );
  }

  Future<void> _playClick() async {
    await _player.stop();
    await _player.play(_tickSource);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaceColor = theme.colorScheme.surface;
    final borderColor = theme.dividerColor;

    return Container(
      width: 140,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _CircleIconButton(
                icon: Icons.remove,
                onPressed: () => _updateBpm(-1),
              ),
              SizedBox(
                width: 48,
                child: TextField(
                  controller: _controller,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  maxLength: 3,
                  decoration: const InputDecoration(
                    counterText: '',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 4),
                    border: OutlineInputBorder(),
                  ),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  onSubmitted: _handleManualInput,
                ),
              ),
              _CircleIconButton(
                icon: Icons.add,
                onPressed: () => _updateBpm(1),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 32,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: EdgeInsets.zero,
              ),
              onPressed: _togglePlay,
              child: Icon(
                _isPlaying ? Icons.pause : Icons.play_arrow,
                size: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;

  const _CircleIconButton({
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 32,
      height: 32,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          shape: const CircleBorder(),
          padding: EdgeInsets.zero,
          minimumSize: Size.zero,
        ),
        onPressed: onPressed,
        child: Icon(
          icon,
          size: 18,
        ),
      ),
    );
  }
}
