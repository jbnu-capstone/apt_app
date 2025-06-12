import 'dart:io';

import 'package:apt/_constants.dart';
import 'package:apt/util/list_notifier.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Network / User
final userP = StateProvider<String>((ref) => '');

// Tab
final currentTabIdP = StateProvider<String>((ref) => KEY_HOME);
final openTabsP = ListNotifierProvider<String>((ref) => ListNotifier<String>([]));

// Score
final currentScoreFileP = StateProvider<File>((ref) => File('/'));
final predictedScorePositionP = StateProvider<Rect>((ref) => Rect.zero);
final predictedScorePageP = StateProvider<int>((ref) => 0);

final highlightedScorePositionP = StateProvider<Offset>((ref) => Offset.zero);

// Score PDF
final pdfSizeP = StateProvider<Size>((ref) => Size(1181, 834));
final pdfOffsetP = StateProvider<Offset>((ref) => Offset.zero);
final pdfZoomP = StateProvider<double>((ref) => 1);
final pdfScaleFactorP = StateProvider<double>((ref) => 1);

// Settings
