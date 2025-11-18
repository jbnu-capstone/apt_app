import 'package:apt/_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class TabItem extends StatelessWidget {
  final String tabId;
  final bool isCurrent;

  const TabItem({super.key, required this.tabId, required this.isCurrent});

  @override
  Widget build(BuildContext context) {
    return Container();
  }
}

class TabList extends ConsumerWidget {
  const TabList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var currentTabId = ref.watch(currentTabIdP);
    var tabs = ref.watch(openTabsP);

    return ListView(
      children: [
        for (var t in tabs)
          TabItem(
            tabId: t,
            isCurrent: currentTabId == t,
          )
      ],
    );
  }
}
