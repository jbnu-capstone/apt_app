import 'dart:io';

import 'package:apt/_providers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class Home extends ConsumerStatefulWidget {
  const Home({super.key});

  @override
  HomeState createState() => HomeState();
}

class HomeState extends ConsumerState<Home> {
  final String _pdfFileName = 'NONE';

  Future<void> _pickPDF() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        'pdf'
      ],
    );

    if (result != null) {
      final File file = File(result.files.single.path!);
      ref.read(currentScoreP.notifier).state = file;
      ref.read(currentTabIdP.notifier).state = 'score';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            ElevatedButton(
              onPressed: _pickPDF,
              child: const Text('Upload PDF'),
            ),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Text('Selected PDF: $_pdfFileName'),
            ),
          ],
        ),
      ),
    );
  }
}
