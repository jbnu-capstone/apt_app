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
final currentScoreP = StateProvider<File>((ref) => File('/'));
final scoreOffset = StateProvider<Offset>((ref) => Offset(220, 200));
final scoreOffset2 = StateProvider<Offset>((ref) => Offset(240, 320));
final scorePage = StateProvider<int>((ref) => 0);

// Settings
