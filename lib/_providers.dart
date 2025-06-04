import 'dart:io';

import 'package:apt/_constants.dart';
import 'package:apt/util/list_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Network / User
final userP = StateProvider<String>((ref) => '');
final serverUrlP = StateProvider<String>((ref) => 'ws://210.117.175.69:4080/ws');

// Tab / Score
final currentTabIdP = StateProvider<String>((ref) => KEY_HOME);
final openTabsP = ListNotifierProvider<String>((ref) => ListNotifier<String>([]));
final currentScoreP = StateProvider<File>((ref) => File('/'));

// Settings
