import 'dart:typed_data';

import 'package:apt/util/list_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Network / User
final userP = StateProvider<String>((ref) => '');
final serverUrlP = StateProvider<String>((ref) => '');

// Tab / Score
final currentTabIndexP = StateProvider<int>((ref) => 0);
final currentTabsP = ListNotifierProvider<String>((ref) => ListNotifier<String>([]));
final currentScoreP = StateProvider<Uint8List>((ref) => Uint8List(0));

// Settings
