import 'package:flutter/material.dart';
import 'stroke_model.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

class PdfDrawingPainter extends CustomPainter {
  final List<PdfStroke> strokes;
  final PdfViewerController controller;

  PdfDrawingPainter({required this.strokes, required this.controller});

  @override
  void paint(Canvas canvas, Size size) {
    final double zoom = controller.zoomLevel;
    final Offset offset = controller.scrollOffset;
    final int currentPage = controller.pageNumber;

    for (final stroke in strokes) {
      if (stroke.page != currentPage) continue;

      final paint = Paint()
        ..color = Color(int.parse('FF${stroke.colorHex.substring(1)}', radix: 16))
        ..strokeWidth = stroke.thickness
        ..style = PaintingStyle.stroke;

      final path = Path()..moveTo(
        stroke.points.first.dx * zoom - offset.dx,
        stroke.points.first.dy * zoom - offset.dy,
      );

      for (var point in stroke.points.skip(1)) {
        path.lineTo(point.dx * zoom - offset.dx, point.dy * zoom - offset.dy);
      }

      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(PdfDrawingPainter oldDelegate) => true;
}
