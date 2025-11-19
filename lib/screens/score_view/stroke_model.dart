// lib/screens/score_view/stroke_model.dart
import 'dart:ui';

/// PDF 내부 좌표(페이지 번호 + 포인트 단위 위치) 정보를 담는 모델
class PdfStroke {
  final int page;              // 페이지 번호 (1부터 시작)
  final String colorHex;       // e.g. "#FF0000"
  final double thickness;      // 포인트 단위 선 굵기
  final List<Offset> points;   // PDF 내부 좌표 리스트 (포인트 단위)

  PdfStroke({
    required this.page,
    required this.colorHex,
    required this.thickness,
    List<Offset>? points,
  }) : points = points ?? [];

  /// JSON 직렬화를 위해 Map으로 변환
  Map<String, dynamic> toJson() => {
        'page': page,
        'color': colorHex,
        'thickness': thickness,
        'points': points
            .map((pt) => {'x': pt.dx.toDouble(), 'y': pt.dy.toDouble()})
            .toList(),
      };

  /// JSON 디코딩 시 다시 객체로 복원
  static PdfStroke fromJson(Map<String, dynamic> json) {
    return PdfStroke(
      page: json['page'] as int,
      colorHex: json['color'] as String,
      thickness: (json['thickness'] as num).toDouble(),
      points: (json['points'] as List<dynamic>)
          .map((e) => Offset(
                (e['x'] as num).toDouble(),
                (e['y'] as num).toDouble(),
              ))
          .toList(),
    );
  }
}
