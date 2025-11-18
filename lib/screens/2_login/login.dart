import 'package:apt/_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:logging/logging.dart';

final _logger = Logger('LoginScreen');

class Login extends ConsumerWidget {
  const Login({super.key});

  Future<void> _handleSignIn(BuildContext context, WidgetRef ref) async {
    try {
      final user = await GoogleSignIn().signIn();
      if (user != null) {
        ref.read(userP.notifier).state = user.email;
        if (context.mounted) context.go('/screen');
      }
    } catch (error) {
      _logger.severe('로그인 실패: $error');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text("Google Login")),
      body: Center(
          child: ElevatedButton.icon(
        icon: const Icon(Icons.login),
        label: const Text("Sign in with Google"),
        onPressed: () => _handleSignIn(context, ref),
      )),
    );
  }
}
