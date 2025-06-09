import 'package:apt/screens/score_view/mic_open_button.dart';
import 'package:apt/screens/score_view/pdf_viewer_with_drawing.dart';
import 'package:flutter/material.dart';

class ScoreView extends StatelessWidget {
  const ScoreView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // PDF 뷰어가 전체 화면을 차지
          const PdfViewerWithDrawing(),

          // 마이크 버튼을 오른쪽 하단에 배치
          Positioned(
            bottom: 20,
            right: 20,
            child: const MicOpenButton(),
          ),
        ],
      ),
    );
  }
}
