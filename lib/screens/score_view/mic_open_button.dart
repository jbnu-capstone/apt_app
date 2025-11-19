import 'dart:async';
import 'dart:typed_data';

import 'package:apt/util/network.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:logger/logger.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class MicOpenButton extends ConsumerStatefulWidget {
  final Function(bool)? onMicToggle;

  const MicOpenButton({
    super.key,
    this.onMicToggle,
  });

  @override
  MicOpenButtonState createState() => MicOpenButtonState();
}

class MicOpenButtonState extends ConsumerState<MicOpenButton> {
  late WebSocketChannel _channel;

  bool _isMicOpen = false;
  bool _isRecording = false;

  late FlutterSoundRecorder _audioRecorder;

  final StreamController<Uint8List> _streamController = StreamController();
  Timer? _recordingTimer;
  final List<int> _audioData = List.empty(growable: true);
  StreamSubscription<Uint8List>? _streamSubscription;

  @override
  void initState() {
    super.initState();
    _channel = networkUtil.getChannel("audio_ws");
    _audioRecorder = FlutterSoundRecorder(logLevel: Level.off);
  }

  Future<void> _toggleMic() async {
    if (_isMicOpen) {
      await _stopRecording();
    } else {
      await _startRecording();
    }
  }

  Future<void> _startRecording() async {
    try {
      await _audioRecorder.openRecorder();

      setState(() {
        _isMicOpen = true;
        _isRecording = true;
      });

      widget.onMicToggle?.call(true);

      await _audioRecorder.startRecorder(
        codec: Codec.pcm16,
        toStream: _streamController.sink,
        numChannels: 1,
        sampleRate: 22050,
        bitRate: 352800,
      );

      if (_streamSubscription == null) {
        _streamSubscription = _streamController.stream.listen((d) => _audioData.addAll(d));
      } else {
        _streamSubscription?.resume();
      }

      // 0.5초마다 녹음 데이터 전송
      _recordingTimer = Timer.periodic(Duration(milliseconds: 500), (timer) async => await _recordAndSend());
    } catch (e) {
      print('녹음 시작 오류: $e');
    }
  }

  Future<void> _stopRecording() async {
    try {
      if (_isRecording) await _audioRecorder.stopRecorder();

      _audioData.clear();
      _recordingTimer?.cancel();
      _streamSubscription?.pause();

      setState(() {
        _isMicOpen = false;
        _isRecording = false;
      });

      widget.onMicToggle?.call(false);
    } catch (e) {
      print('녹음 중지 오류: $e');
    }
  }

  Future<void> _recordAndSend() async {
    final now = DateTime.now();
    try {
      if (_isRecording) {
        _channel.sink.add(_audioData);

        // if (_audioData.isNotEmpty) {
        //   // PCM16 데이터의 바이트 정보 출력
        //   print('PCM16 데이터 크기: ${_audioData.length} 바이트');

        //   // 첫 10개의 샘플 값 출력 (2바이트씩 읽기)
        //   print('첫 10개 샘플 값:');
        //   for (int i = 0; i < min(20, _audioData.length); i += 2) {
        //     if (i + 1 < _audioData.length) {
        //       // 2바이트를 16비트 정수로 변환 (Little Endian)
        //       int sample = _audioData[i] | (_audioData[i + 1] << 8);
        //       print('샘플 ${i ~/ 2}: $sample');
        //     }
        //   }
        // }

        _audioData.clear();
      }
    } catch (e) {
      print('오디오 전송 오류: $e');
    }
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _audioRecorder.closeRecorder();
    _channel.sink.close();
    _streamController.close();
    _audioData.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _isMicOpen ? Colors.red.withAlpha(26) : Colors.grey.withAlpha(26),
        borderRadius: BorderRadius.circular(20),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: _toggleMic,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _isMicOpen ? '연주 멈추기' : '연주 시작하기',
              style: TextStyle(
                color: _isMicOpen ? Colors.red : Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              _isMicOpen ? Icons.pause : Icons.play_arrow,
              color: _isMicOpen ? Colors.red : Colors.grey,
              size: 28,
            ),
          ],
        ),
      ),
    );
  }

}
