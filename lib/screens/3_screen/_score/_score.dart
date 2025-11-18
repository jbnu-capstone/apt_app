// ignore_for_file: avoid_print

import 'dart:convert';

import 'package:apt/_providers.dart';
import 'package:apt/screens/3_screen/_score/highlight.dart';
import 'package:apt/screens/3_screen/_score/mic_open_button.dart';
import 'package:apt/screens/3_screen/_score/pdf_viewer.dart';
import 'package:apt/util/network.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class Score extends ConsumerStatefulWidget {
  final Function(double x, double y)? onTap;

  const Score({
    super.key,
    this.onTap,
  });

  @override
  ScoreState createState() => ScoreState();
}

class ScoreState extends ConsumerState<Score> {
  late WebSocketChannel _channel;
  Offset? _highlightPosition; // 단일 하이라이트 위치
  bool _isMicActive = false;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (!_isInitialized) {
      _initializeWebSocket();
      _isInitialized = true;
    }
  }

  Offset calculateCoords(Offset point) {
    return Offset(1, 1);
  }

  void _initializeWebSocket() {
    print("initWebSocket!");
    try {
      _channel = networkUtil.getChannel("ws");

      _channel.stream.listen(
        (message) {
          print("MESSAGE: $message");

          if (message.toString().contains("x1")) {
            Map<String, dynamic> data = jsonDecode(message);

            if (data.length == 4) {
              double x1 = double.parse(data["x1"].toString());
              double y1 = double.parse(data["y1"].toString());
              double x2 = double.parse(data["x2"].toString());
              double y2 = double.parse(data["y2"].toString());
              int page = int.parse(data["page_number"].toString());

              ref.read(scoreOffset.notifier).state = Offset(x1, y1);
              ref.read(scorePage.notifier).state = page;

              print("POINT: ${ref.read(scoreOffset).toString()}");

              final now = DateTime.now();
              print("받은 시간 : ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}.${now.millisecond.toString().padLeft(3, '0')}");
            }
          }
        },
        onError: (error) {
          print('WebSocket 에러 발생: $error');
          // 여기서 에러 처리 로직 추가 가능
        },
        onDone: () {
          print('WebSocket 연결 종료');
          // 연결이 종료되었을 때의 처리 로직 추가 가능
        },
      );
    } catch (e) {
      print('WebSocket 연결 실패: $e');
      // 연결 실패 시 처리 로직 추가 가능
    }
  }

  void _onMicToggle(bool isActive) {
    setState(() {
      _isMicActive = isActive;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          // PDF 뷰어와 하이라이트 영역
          Expanded(
            child: Stack(
              children: [
                // PDF 뷰어
                Positioned.fill(child: PdfViewer()),
                // 단일 하이라이트
                if (_highlightPosition != null)
                  Highlight(
                    x: _highlightPosition!.dx,
                    y: _highlightPosition!.dy,
                    size: 24,
                  ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: MicOpenButton(
                    onMicToggle: _onMicToggle,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
