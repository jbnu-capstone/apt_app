import 'dart:convert';
import 'dart:io';

import 'package:apt/_providers.dart';
import 'package:apt/screens/score_view/highlight.dart';
import 'package:apt/screens/score_view/metronome.dart';
import 'package:apt/screens/score_view/tuner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import 'pdf_drawing_painter.dart';
import 'stroke_model.dart';

class PdfViewerWithDrawing extends ConsumerStatefulWidget {
  const PdfViewerWithDrawing({super.key});

  @override
  PdfViewerWithDrawingState createState() => PdfViewerWithDrawingState();
}

class PdfViewerWithDrawingState extends ConsumerState<PdfViewerWithDrawing> with TickerProviderStateMixin {
  late PdfViewerController _pdfController;
  late AnimationController _scrollAnimationController;
  late Animation<Offset> _scrollAnimation;

  List<PdfStroke> _strokes = [];
  PdfStroke? _currentStroke;

  bool _isDrawing = false;
  bool _isErasing = false;
  bool _showTuner = false;
  bool _showMetronome = false;

  Color _selectedColor = Colors.red;
  double _selectedThickness = 3.0;

  // PDF 페이지 정보 저장을 위한 변수들
  Size? _pdfPageSize;
  bool _isDocumentLoaded = false;

  @override
  void initState() {
    super.initState();
    _pdfController = PdfViewerController();
    
    // 스크롤 애니메이션 컨트롤러 초기화
    _scrollAnimationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    // 초기 애니메이션 설정 (현재 스크롤 위치에서 시작)
    _scrollAnimation = Tween<Offset>(
      begin: Offset.zero,
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _scrollAnimationController,
      curve: Curves.linear,
    ));
    
    _loadDrawingFromJson();
  }

  @override
  void dispose() {
    _scrollAnimationController.dispose();
    super.dispose();
  }

  Future<void> _loadDrawingFromJson() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final name = ref.watch(currentScoreFileP).path.split('/').last;
      final file = File('${dir.path}/$name.drawing.json');
      if (!await file.exists()) return;

      final content = await file.readAsString();
      final List<dynamic> jsonData = jsonDecode(content);

      setState(() {
        _strokes = jsonData.map((e) => PdfStroke.fromJson(e as Map<String, dynamic>)).toList();
      });
    } catch (e) {
      print(e);
    }
  }

  Future<void> _saveDrawingToJson() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final name = ref.watch(currentScoreFileP).path.split('/').last;
      final file = File('${dir.path}/$name.drawing.json');
      final data = _strokes.map((s) => s.toJson()).toList();
      await file.writeAsString(jsonEncode(data));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('저장되었습니다.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('저장 오류: $e')),
        );
      }
    }
  }

  void _clearAllStrokes() {
    setState(() {
      _strokes.clear();
    });
  }

  void _eraseAtPosition(Offset localPosition) {
    final double zoom = _pdfController.zoomLevel;
    final Offset scroll = _pdfController.scrollOffset;
    final int currentPage = _pdfController.pageNumber;

    setState(() {
      _strokes.removeWhere((stroke) {
        if (stroke.page != currentPage) return false;
        return stroke.points.any((pt) {
          final double dx = pt.dx * zoom - scroll.dx;
          final double dy = pt.dy * zoom - scroll.dy;
          return (Offset(dx, dy) - localPosition).distance < 20.0;
        });
      });
    });
  }

  void _onPanStart(DragStartDetails details) {
    if (!_isDrawing) return;

    final double zoom = _pdfController.zoomLevel;
    final Offset scroll = _pdfController.scrollOffset;
    final Offset widgetPos = details.localPosition;

    final double pdfX = (widgetPos.dx + scroll.dx) / zoom;
    final double pdfY = (widgetPos.dy + scroll.dy) / zoom;

    final PdfStroke stroke = PdfStroke(
      page: _pdfController.pageNumber,
      colorHex: '#${_selectedColor.value.toRadixString(16).substring(2)}',
      thickness: _selectedThickness,
      points: [
        Offset(pdfX, pdfY)
      ],
    );

    setState(() {
      _currentStroke = stroke;
      _strokes.add(stroke);
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_isDrawing && _currentStroke != null) {
      final double zoom = _pdfController.zoomLevel;
      final Offset scroll = _pdfController.scrollOffset;
      final Offset widgetPos = details.localPosition;
      final double pdfX = (widgetPos.dx + scroll.dx) / zoom;
      final double pdfY = (widgetPos.dy + scroll.dy) / zoom;

      setState(() {
        _currentStroke!.points.add(Offset(pdfX, pdfY));
      });
    } else if (_isErasing) {
      _eraseAtPosition(details.localPosition);
    }
  }

  void _onPanEnd(DragEndDetails details) {
    _currentStroke = null;
  }

  Rect _computeInkBounds(PdfStroke stroke) {
    if (stroke.points.isEmpty) return Rect.zero;
    double minX = stroke.points.first.dx;
    double maxX = stroke.points.first.dx;
    double minY = stroke.points.first.dy;
    double maxY = stroke.points.first.dy;

    for (var pt in stroke.points) {
      if (pt.dx < minX) minX = pt.dx;
      if (pt.dx > maxX) maxX = pt.dx;
      if (pt.dy < minY) minY = pt.dy;
      if (pt.dy > maxY) maxY = pt.dy;
    }

    final double margin = stroke.thickness;
    return Rect.fromLTRB(
      minX - margin,
      minY - margin,
      maxX + margin,
      maxY + margin,
    );
  }

  Future<void> _handleBack() async {
    // final shouldSave = await showDialog<bool>(
    //   context: context,
    //   builder: (context) => AlertDialog(
    //     title: const Text('저장하시겠습니까?'),
    //     content: const Text('현재 드로잉을 저장하시겠습니까?'),
    //     actions: [
    //       TextButton(
    //         onPressed: () => Navigator.of(context).pop(false),
    //         child: const Text('아니요'),
    //       ),
    //       TextButton(
    //         onPressed: () => Navigator.of(context).pop(true),
    //         child: const Text('예'),
    //       ),
    //     ],
    //   ),
    // );

    // if (shouldSave == true) {
    //   final file = ref.read(currentScoreFileP);
    //   await _saveDrawingToJson();
    // }
    // if (context.mounted) {
    //   context.go('/');

    //   final tabId = ref.read(currentTabIdP);
    //   if (tabId == 'score') {
    //     Navigator.of(context).pop();
    //   }
    // }
    await _saveDrawingToJson();

    // 저장 끝나면 뒤로
    if (context.mounted) {
      Navigator.of(context).pop();
    }
  }

  void _onDocumentLoaded(PdfDocumentLoadedDetails details) {
    setState(() {
      _isDocumentLoaded = true;
    });

    // PDF 페이지 사이즈를 provider에 할당
    if (details.document.pages.count > 0) {
      final page = details.document.pages[0];
      final Size pageSize = Size(page.size.width, page.size.height);

      ref.read(pdfSizeP.notifier).state = pageSize;
    }

    // PDF 문서가 로드된 후 초기 스크롤 위치 설정
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _updateScrollPosition();
      }
    });
  }

  void _updateScrollPosition() {
    if (!_isDocumentLoaded || !mounted) return;

    // `highlightedScorePositionP`는 하이라이트 위젯의 화면상 중앙 Y좌표입니다.
    final highlightedPosition = ref.read(highlightedScorePositionP);

    final screenSize = MediaQuery.of(context).size;
    final screenHeight = screenSize.height;
    final screenWidth = screenSize.width;

    final currentScroll = _pdfController.scrollOffset;

    final Offset targetOffset = currentScroll + highlightedPosition - Offset(screenWidth / 2, screenHeight / 3);

    // 애니메이션을 사용하여 부드럽게 이동
    _animateScrollTo(targetOffset);
  }

  void _animateScrollTo(Offset targetOffset) {
    // 현재 스크롤 위치를 시작점으로 설정 (애니메이션 중간에서도 현재 위치에서 시작)
    final currentOffset = _scrollAnimationController.isAnimating ? _scrollAnimation.value : _pdfController.scrollOffset;

    // 새로운 Tween 생성
    _scrollAnimation = Tween<Offset>(
      begin: currentOffset,
      end: targetOffset,
    ).animate(CurvedAnimation(
      parent: _scrollAnimationController,
      curve: Curves.linear,
    ));

    // 애니메이션 리스너 추가
    _scrollAnimation.addListener(_onScrollAnimationUpdate);

    // 애니메이션 시작 (항상 0부터 시작)
    _scrollAnimationController.forward(from: 0.0);
  }

  void _onScrollAnimationUpdate() {
    if (_isDocumentLoaded && mounted) {
      _pdfController.jumpTo(
        xOffset: _scrollAnimation.value.dx,
        yOffset: _scrollAnimation.value.dy,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // scoreOffset과 scorePage 변경을 모두 감지
    ref.listen(predictedScorePositionP, (prev, next) {
      if (_isDocumentLoaded) {
        _updateScrollPosition();
      }
    });

    ref.listen(predictedScorePageP, (prev, next) {
      if (_isDocumentLoaded) {
        _updateScrollPosition();
      }
    });

    _pdfController.addListener(() {
      final screenSize = MediaQuery.of(context).size;
      final viewportWidth = screenSize.width;

      ref.read(pdfOffsetP.notifier).state = _pdfController.scrollOffset;
      ref.read(pdfZoomP.notifier).state = _pdfController.zoomLevel;
      ref.read(pdfScaleFactorP.notifier).state = viewportWidth / ref.read(pdfSizeP).width;
    });

    return WillPopScope(
      onWillPop: () async {
        await _saveDrawingToJson();
        return true;
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('PDF'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () async {
              await _saveDrawingToJson();
              context.go('/');
            },
          ),
          actions: [
            Row(
              children: [
                IconButton(
                  icon: Icon(_isDrawing ? Icons.brush : Icons.brush_outlined),
                  onPressed: () {
                    setState(() {
                      _isDrawing = !_isDrawing;
                      if (_isDrawing) _isErasing = false;
                    });
                  },
                  tooltip: '필기 모드',
                ),
                IconButton(
                  icon: Icon(
                    Icons.cleaning_services_outlined,
                    color: _isErasing ? Colors.blue : null,
                  ),
                  onPressed: () {
                    setState(() {
                      _isErasing = !_isErasing;
                      if (_isErasing) _isDrawing = false;
                    });
                  },
                  tooltip: '지우개 모드',
                ),
                PopupMenuButton<Color>(
                  icon: const Icon(Icons.palette),
                  onSelected: (color) => setState(() => _selectedColor = color),
                  itemBuilder: (context) => [
                    PopupMenuItem(value: Colors.red, child: Text('빨강')),
                    PopupMenuItem(value: Colors.blue, child: Text('파랑')),
                    PopupMenuItem(value: Colors.green, child: Text('초록')),
                    PopupMenuItem(value: Colors.black, child: Text('검정')),
                  ],
                ),
                PopupMenuButton<double>(
                  icon: const Icon(Icons.linear_scale),
                  onSelected: (th) => setState(() => _selectedThickness = th),
                  itemBuilder: (context) => [
                    PopupMenuItem(value: 2.0, child: Text('두께 2')),
                    PopupMenuItem(value: 4.0, child: Text('두께 4')),
                    PopupMenuItem(value: 6.0, child: Text('두께 6')),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _clearAllStrokes,
                  tooltip: '전체 필기 삭제',
                ),
                IconButton(
                  icon: const Icon(Icons.save_outlined),
                  onPressed: _saveDrawingToJson,
                  tooltip: '필기 저장',
                ),
                IconButton(
                  icon: Icon(
                    Icons.graphic_eq,
                    color: _showTuner ? Colors.blue : null,
                  ),
                  onPressed: () {
                    setState(() {
                      _showTuner = !_showTuner;
                      if (_showTuner) _showMetronome = false;
                    });
                  },
                  tooltip: '튜너',
                ),
                IconButton(
                  icon: Icon(
                    Icons.av_timer,
                    color: _showMetronome ? Colors.blue : null,
                  ),
                  onPressed: () {
                    setState(() {
                      _showMetronome = !_showMetronome;
                      if (_showMetronome) _showTuner = false;
                    });
                  },
                  tooltip: '메트로놈',
                ),
              ]
                  .expand((w) => [
                        w,
                        const SizedBox(width: 4)
                      ])
                  .toList(),
            ),
          ],
        ),
        body: Stack(
          children: [
            SfPdfViewer.file(
              ref.watch(currentScoreFileP),
              controller: _pdfController,
              enableDoubleTapZooming: true,
              onDocumentLoaded: _onDocumentLoaded,
              pageSpacing: 1,
              scrollDirection: PdfScrollDirection.vertical,
            ),
            Highlight(),
            IgnorePointer(
              ignoring: !_isDrawing && !_isErasing,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onPanStart: _onPanStart,
                onPanUpdate: _onPanUpdate,
                onPanEnd: _onPanEnd,
                child: CustomPaint(
                  painter: PdfDrawingPainter(
                    strokes: _strokes,
                    controller: _pdfController,
                  ),
                  size: Size.infinite,
                ),
              ),
            ),
            if (_showTuner)
              Positioned(
                top: 8,
                right: 8,
                child: Material(
                  elevation: 8,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 500,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1c1c1c),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: const TunerSurface(isInline: true),
                  ),
                ),
              ),
            if (_showMetronome)
              Positioned(
                top: 8,
                right: 8,
                child: Material(
                  elevation: 8,
                  borderRadius: BorderRadius.circular(12),
                  child: const Metronome(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
