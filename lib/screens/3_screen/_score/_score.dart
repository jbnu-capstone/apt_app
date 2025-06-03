// ignore_for_file: avoid_print

import 'dart:io';

import 'package:apt/screens/3_screen/_score/highlight.dart';
import 'package:apt/screens/3_screen/_score/mic_open_button.dart';
import 'package:apt/screens/3_screen/_score/pdf_viewer.dart';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class Score extends StatefulWidget {
  final String serverUrl;
  final Function(double x, double y)? onTap;
  final File pdfFile;

  const Score({
    super.key,
    required this.serverUrl,
    required this.pdfFile,
    this.onTap,
  });

  @override
  _ScoreState createState() => _ScoreState();
}

class _ScoreState extends State<Score> {
  late WebSocketChannel channel;
  Offset? _highlightPosition; // 단일 하이라이트 위치
  bool _isMicActive = false;

  @override
  void initState() {
    super.initState();
    try {
      channel = WebSocketChannel.connect(Uri.parse(widget.serverUrl));

      channel.stream.listen(
        (message) {
          // 메시지 형식: "x,y"
          print("$message");
          List<String> coordinates = message.split(',');
          if (coordinates.length == 2) {
            double x = double.parse(coordinates[0]);
            double y = double.parse(coordinates[1]);
            print("$x, $y");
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

  void _setHighlight(double x, double y) {
    setState(() {
      _highlightPosition = Offset(x, y);
    });
    widget.onTap?.call(x, y);
  }

  void _clearHighlight() {
    setState(() {
      _highlightPosition = null;
    });
  }

  void _onMicToggle(bool isActive) {
    setState(() {
      _isMicActive = isActive;
    });
  }

  // 외부에서 하이라이트 위치를 설정할 수 있는 메서드
  void moveHighlight(double x, double y) {
    _setHighlight(x, y);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          // 상단 컨트롤 바
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    MicOpenButton(
                      serverUrl: widget.serverUrl,
                      onMicToggle: _onMicToggle,
                    ),
                    SizedBox(width: 16),
                    if (_isMicActive)
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '녹음 중',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                  ],
                ),
                IconButton(
                  icon: Icon(Icons.clear_all),
                  onPressed: _clearHighlight,
                  tooltip: '하이라이트 지우기',
                ),
              ],
            ),
          ),
          // PDF 뷰어와 하이라이트 영역
          Expanded(
            child: GestureDetector(
              onTapDown: (TapDownDetails details) {
                final RenderBox renderBox = context.findRenderObject() as RenderBox;
                final localPosition = renderBox.globalToLocal(details.globalPosition);
                _setHighlight(localPosition.dx, localPosition.dy - 60); // 상단 바 높이 보정
              },
              child: Stack(
                children: [
                  // PDF 뷰어
                  Positioned.fill(
                    child: PdfViewer(pdfFile: widget.pdfFile), // 기존에 구현된 PDF 뷰어
                  ),
                  // 단일 하이라이트
                  if (_highlightPosition != null)
                    Highlight(
                      x: _highlightPosition!.dx,
                      y: _highlightPosition!.dy,
                      size: 24,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
