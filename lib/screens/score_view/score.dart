// ignore_for_file: avoid_print

import 'dart:convert';

import 'package:apt/_providers.dart';
import 'package:apt/screens/score_view/mic_open_button.dart';
import 'package:apt/screens/score_view/pdf_viewer_with_drawing.dart';
import 'package:apt/util/network.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class ScoreView extends ConsumerStatefulWidget {
  final Function(double x, double y)? onTap;

  const ScoreView({
    super.key,
    this.onTap,
  });

  @override
  ScoreState createState() => ScoreState();
}

class ScoreState extends ConsumerState<ScoreView> {
  late WebSocketChannel _channel;
  Rect? _highlightPosition;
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

  void _initializeWebSocket() {
    print("initWebSocket!");
    try {
      _channel = networkUtil.getChannel("ws");

      _channel.stream.listen(
        (message) {
          if (mounted && message.toString().contains("x1")) {
            Map<String, dynamic> data = jsonDecode(message);

            if (data.length == 5) {
              double x1 = double.parse(data["x1"].toString());
              double y1 = double.parse(data["y1"].toString());
              double x2 = double.parse(data["x2"].toString());
              double y2 = double.parse(data["y2"].toString());
              int page = double.parse(data["page_number"].toString()).toInt();

              ref.read(predictedScorePositionP.notifier).state = Rect.fromLTRB(x1, y1, x2, y2);
              ref.read(predictedScorePageP.notifier).state = page;

              print("변환 후 POINT: ($x1, $y1) ($x2, $y2), ${page + 1}");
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
    const pdfViewer = PdfViewerWithDrawing();
    _highlightPosition = ref.watch(predictedScorePositionP);

    return Stack(
      children: [
        // PDF 뷰어
        Positioned.fill(child: pdfViewer),
        Positioned(
          right: 32,
          bottom: 32,
          child: MicOpenButton(
            onMicToggle: _onMicToggle,
          ),
        ),
      ],
    );
  }
}
