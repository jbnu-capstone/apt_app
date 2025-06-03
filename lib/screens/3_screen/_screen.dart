import 'package:apt/_constants.dart';
import 'package:apt/_providers.dart';
import 'package:apt/screens/3_screen/tab_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class Screen extends ConsumerWidget {
  const Screen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var tabIndex = ref.watch(currentTabIndexP);
    var isHome = tabIndex == INDEX_HOME;

    return Stack(
      children: [
        TabList(),
        // isHome ? Home() : Score(),
      ],
    );
  }
}
