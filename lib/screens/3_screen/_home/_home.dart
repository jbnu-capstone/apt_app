import 'dart:typed_data';

import 'package:apt/_providers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class Home extends ConsumerStatefulWidget {
  const Home({super.key});

  @override
  HomeState createState() => HomeState();
}

class HomeState extends ConsumerState<Home> {
  Uint8List _pdfBytes = Uint8List(0);
  String _pdfFileName = 'NONE';

  Future<void> _pickPDF() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        'pdf'
      ],
    );

    if (result != null) {
      setState(() {
        _pdfBytes = result.files.single.bytes ?? Uint8List(0);
        _pdfFileName = result.files.single.name;
      });
      // Navigate to the PDF viewer screen
      if (mounted) {
        ref.read(currentScoreP.notifier).state = _pdfBytes;
        context.go('/score');
      }
    } else {
      // User canceled the picker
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
