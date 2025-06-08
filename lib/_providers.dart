import 'dart:io';

import 'package:flutter_template/_constants.dart';
import 'package:flutter_template/util/list_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Network / User
final userP = StateProvider<String>((ref) => '');

// Tab / Score
final currentTabIdP = StateProvider<String>((ref) => KEY_HOME);
final openTabsP = ListNotifierProvider<String>((ref) => ListNotifier<String>([]));
final currentScoreP = StateProvider<File>((ref) => File('/'));

// Settings
