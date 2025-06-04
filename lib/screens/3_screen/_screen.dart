import 'package:apt/_constants.dart';
import 'package:apt/_providers.dart';
import 'package:apt/screens/3_screen/_home/_home.dart';
import 'package:apt/screens/3_screen/_score/_score.dart';
import 'package:apt/screens/3_screen/tab_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class Screen extends ConsumerWidget {
  const Screen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var tabId = ref.watch(currentTabIdP);
    var isHome = tabId == KEY_HOME;

    return Stack(
      children: [
        TabList(),
        isHome ? Home() : Score(),
      ],
    );
  }
}
