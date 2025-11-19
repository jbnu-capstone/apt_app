import 'package:apt/_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

// Provider for highlight position and size using Rect

class Highlight extends HookConsumerWidget {
  final Color color;
  // final Color borderColor;

  const Highlight({
    super.key,
    this.color = const Color.fromARGB(0, 0, 0, 0),
    // this.borderColor = Colors.orange,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final highlightData = ref.watch(predictedScorePositionP);
    final pdfSize = ref.watch(pdfSizeP);
    final pdfOffset = ref.watch(pdfOffsetP);
    final pdfZoom = ref.watch(pdfZoomP);
    final pdfScaleFactor = ref.watch(pdfScaleFactorP);

    // print('pdfOffset: $pdfOffset, pdfZoom: $pdfZoom, pdfSize: $pdfSize, highlightData: $highlightData');
    
    // 비율값을 실제 화면 좌표로 변환
    final actualPosition = useMemoized(() {
      // 비율값을 PDF 내부 좌표로 변환 (pdfSize는 PDF의 원본 크기)
      final pdfInternalLeft = highlightData.left * pdfSize.width * pdfScaleFactor;
      final pdfInternalTop = highlightData.top * pdfSize.height * pdfScaleFactor;
      final pdfInternalWidth = highlightData.width * pdfSize.width * pdfScaleFactor;
      final pdfInternalHeight = highlightData.height * pdfSize.height * pdfScaleFactor;
      
      // PDF 내부 좌표를 화면 좌표로 변환 (드로잉과 동일한 방식)
      final actualLeft = (pdfInternalLeft - pdfOffset.dx) * pdfZoom;
      final actualTop = (pdfInternalTop - pdfOffset.dy) * pdfZoom;
      final actualWidth = pdfInternalWidth * pdfZoom;
      final actualHeight = pdfInternalHeight * pdfZoom;

      return Rect.fromLTWH(actualLeft, actualTop, actualWidth, actualHeight);
    }, [
      highlightData,
      pdfSize,
      pdfOffset,
      pdfZoom,
      pdfScaleFactor,
    ]);

    final previousActualPosition = usePrevious(actualPosition);
    final previousHighlightData = usePrevious(highlightData);

    // useAnimationController로 애니메이션 컨트롤러 생성
    final animationController = useAnimationController(
      duration: const Duration(milliseconds: 300),
    );

    // Tween은 한 번만 생성하고, 이후에는 begin/end 값만 변경합니다.
    final positionTween = useMemoized(() => RectTween(begin: actualPosition, end: actualPosition));
    final scaleTween = useMemoized(() => Tween<double>(begin: 1.0, end: 1.0));

    // Tween으로부터 Animation을 생성합니다.
    final positionAnimation = useMemoized(() => positionTween.animate(CurvedAnimation(parent: animationController, curve: Curves.linear)), [
      animationController
    ]);

    final scaleAnimation = useMemoized(() => scaleTween.animate(CurvedAnimation(parent: animationController, curve: Curves.linear)), [
      animationController
    ]);

    // highlightData 변경시 애니메이션 처리
    useEffect(() {
      final didHighlightChange = previousHighlightData != null && previousHighlightData != highlightData;

      if (didHighlightChange) {
        // 위치 애니메이션의 시작점을 현재 애니메이션 값으로 설정
        positionTween.begin = positionAnimation.value ?? previousActualPosition ?? actualPosition;
        positionTween.end = actualPosition;

        // 스케일 애니메이션의 시작점을 현재 스케일 값으로 설정
        scaleTween.begin = scaleAnimation.value;
        scaleTween.end = 1.0;

        animationController.forward(from: 0.0);
      } else {
        // 줌/이동 시에는 애니메이션 없이 바로 위치를 업데이트
        animationController.stop();
        positionTween.begin = actualPosition;
        positionTween.end = actualPosition;
        scaleTween.begin = 1.0;
        scaleTween.end = 1.0;
        
        // 줌/이동 시에도 highlightedScorePositionP 값을 업데이트합니다.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            ref.read(highlightedScorePositionP.notifier).state = actualPosition.center;
          }
        });
      }
      return null;
    }, [
      actualPosition,
      highlightData,
      previousHighlightData
    ]);

    useEffect(() {
      void listener() {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final currentRect = positionAnimation.value;
          if (currentRect != null && context.mounted) {
            ref.read(highlightedScorePositionP.notifier).state = currentRect.center;
          }
        });
      }

      animationController.addListener(listener);
      return () => animationController.removeListener(listener);
    }, [
      animationController,
      positionAnimation
    ]);

    return AnimatedBuilder(
      animation: animationController,
      builder: (context, child) {
        final currentRect = positionAnimation.value;
        if (currentRect == null) {
          return const SizedBox.shrink();
        }
        return Positioned(
          left: currentRect.left,
          top: currentRect.top,
          child: Transform.scale(
            scale: scaleAnimation.value,
            child: Container(
              width: currentRect.width,
              height: currentRect.height,
              decoration: BoxDecoration(
                color: color,
                // border: Border.all(color: borderColor, width: 2),
                // borderRadius: BorderRadius.circular(4),
                // boxShadow: [
                //   BoxShadow(
                //     color: borderColor.withAlpha(100),
                //     blurRadius: 8,
                //     spreadRadius: 2,
                //   ),
                // ],
              ),
            ),
          ),
        );
      },
    );
  }
}
