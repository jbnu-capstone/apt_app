import 'package:apt/screens/1_splash/_splash.dart';
import 'package:apt/screens/2_login/login.dart';
import 'package:apt/screens/3_screen/_screen.dart';
import 'package:apt/util/network.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:permission_handler/permission_handler.dart';

void removeHive() {}

Future<void> hiveInit() async {
  await Hive.initFlutter();
  // Hive.registerAdapter(SomeAdapter());
}

Future<void> grantPermission() async {
  await Permission.microphone.request();
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");
  await hiveInit();
  networkUtil = NetworkUtil();

  runApp(ProviderScope(child: MyApp()));

  await grantPermission();
}

final themeSeedColorProvider = StateProvider<Color>((ref) => Colors.deepPurple);

class MyApp extends ConsumerWidget {
  MyApp({super.key});

  final GoRouter _router = GoRouter(
    routes: [
      ShellRoute(
        builder: (context, state, child) {
          return Scaffold(
            body: SafeArea(
              child: child,
            ),
          );
        },
        routes: [
          GoRoute(
            path: '/',
            builder: (c, s) => Splash(),
          ),
          GoRoute(
            path: '/login',
            builder: (c, s) => Login(),
          ),
          GoRoute(
            path: '/screen',
            builder: (c, s) => Screen(),
          )
          // GoRoute(
          //   path: '/home',
          //   builder: (context, state) => const HomeScreen(),
          // ),
          // GoRoute(
          //   path: '/score',
          //   builder: (context, state) {
          //     final pdfFile = state.extra as File;
          //     return PdfViewer(pdfFile: pdfFile);
          //   },
          // ),
        ],
      ),
    ],
  );

  /*---------build---------*/
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeSeedColor = ref.watch(themeSeedColorProvider);

    return MaterialApp.router(
      title: 'APT',
      theme: ThemeData(
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          brightness: Brightness.light,
          seedColor: themeSeedColor,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          brightness: Brightness.dark,
          seedColor: themeSeedColor,
        ),
        useMaterial3: true,
      ),
      routerDelegate: _router.routerDelegate,
      routeInformationParser: _router.routeInformationParser,
      routeInformationProvider: _router.routeInformationProvider,
      debugShowCheckedModeBanner: false,
    );
  }
}
