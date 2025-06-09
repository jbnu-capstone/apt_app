import 'dart:io';
import 'dart:convert';

import 'package:flutter_template/_providers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import '../score_view/pdf_viewer_with_drawing.dart';

class FolderViewScreen extends ConsumerStatefulWidget {
  final Directory folder;
  const FolderViewScreen({super.key, required this.folder});

  @override
  ConsumerState<FolderViewScreen> createState() => _FolderViewScreenState();
}

class _FolderViewScreenState extends ConsumerState<FolderViewScreen> {
  List<File> _pdfFiles = [];
  List<Directory> _allFolders = [];

  @override
  void initState() {
    super.initState();
    _loadFolderPdfs();
    _loadAllFolders();
  }

  void _loadFolderPdfs() {
    final files = widget.folder
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.pdf'))
        .toList();

    setState(() {
      _pdfFiles = files;
    });
  }

  Future<void> _loadAllFolders() async {
    final baseDir = await getApplicationDocumentsDirectory();
    final dirs = baseDir
        .listSync()
        .whereType<Directory>()
        .where((d) => d.path != widget.folder.path)
        .toList();

    setState(() {
      _allFolders = dirs;
    });
  }

  void _openPDF(File file) {
  if (file.existsSync()) {
    ref.read(currentScoreP.notifier).state = file;
    ref.read(currentTabIdP.notifier).state = 'score';
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfViewerWithDrawing(pdfFile: file),
      ),
    );
  } else {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('파일이 존재하지 않습니다.')),
    );
  }
}

  Future<void> _deletePDF(File file) async {
    if (await file.exists()) {
      await file.delete();
      _loadFolderPdfs();
    }
  }

  Future<void> _movePdfToFolder(File file) async {
    if (_allFolders.isEmpty) return;

    final folderNames = _allFolders.map((f) => f.path.split('/').last).toList();
    String? selected = folderNames.first;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('이동할 폴더 선택'),
        content: DropdownButtonFormField<String>(
          value: selected,
          items: folderNames
              .map((name) => DropdownMenuItem(value: name, child: Text(name)))
              .toList(),
          onChanged: (value) => selected = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () async {
              if (selected != null) {
                final baseDir = await getApplicationDocumentsDirectory();
                final targetDir = Directory('${baseDir.path}/$selected');
                final newPath = '${targetDir.path}/${file.path.split('/').last}';

                await file.copy(newPath);
                await file.delete();

                _loadFolderPdfs();
              }
              Navigator.pop(context);
            },
            child: const Text('이동'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickPDF() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result != null && result.files.single.path != null) {
      final picked = File(result.files.single.path!);
      final fileName = picked.path.split('/').last;
      final newPath = '${widget.folder.path}/$fileName';

      await picked.copy(newPath);
      _loadFolderPdfs();
    }
  }

  @override
  Widget build(BuildContext context) {
    final folderName = widget.folder.path.split('/').last;

    return Scaffold(
      appBar: AppBar(
        title: Text('📁 $folderName'),
      ),
      body: _pdfFiles.isEmpty
          ? const Center(child: Text('이 폴더에 PDF가 없습니다.'))
          : ListView.builder(
              itemCount: _pdfFiles.length,
              itemBuilder: (context, index) {
                final file = _pdfFiles[index];
                final fileName = file.path.split('/').last;

                return ListTile(
                  leading: const Icon(Icons.picture_as_pdf),
                  title: Text(fileName),
                  onTap: () => _openPDF(file),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.drive_file_move),
                        onPressed: () => _movePdfToFolder(file),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () => _deletePDF(file),
                      ),
                    ],
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _pickPDF,
        child: const Icon(Icons.add),
      ),
    );
  }
}