// ignore_for_file: use_build_context_synchronously

import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';

import 'package:flutter_template/_providers.dart';
import 'folder_view_screen.dart';
import '../score_view/pdf_viewer_with_drawing.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  List<File> _pdfFiles = [];
  List<Directory> _folders = [];
  List<File> _searchResults = [];
  String _searchQuery = '';
  bool _isGridView = true;

  @override
  void initState() {
    super.initState();
    _loadPdfPaths();
    _loadFolders();
  }

  Future<void> _savePdfPaths() async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/pdf_list.json');
    final paths = _pdfFiles.map((f) => f.path).toList();
    await file.writeAsString(jsonEncode(paths));
  }

  Future<void> _loadPdfPaths() async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/pdf_list.json');
    if (await file.exists()) {
      final content = await file.readAsString();
      final paths = List<String>.from(jsonDecode(content));
      final files = paths.map((p) => File(p)).where((f) => f.existsSync()).toList();
      setState(() => _pdfFiles = files);
    }
  }

  Future<void> _pickPDF() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (result != null && result.files.single.path != null) {
      final pickedPath = result.files.single.path!;
      final originalFile = File(pickedPath);

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = originalFile.path.split('/').last;
      final appDir = await getApplicationDocumentsDirectory();
      final uniqueFilePath = '${appDir.path}/$timestamp\_$fileName';
      final newFile = await originalFile.copy(uniqueFilePath);

      setState(() {
        _pdfFiles.insert(0, newFile);
      });
      await _savePdfPaths();
      context.go('/pdf-viewer', extra: newFile);
    }
  }

  void _openPDF(File file) {
    if (file.existsSync()) {
      ref.read(currentScoreP.notifier).state = file;
      ref.read(currentTabIdP.notifier).state = 'score';
      context.go('/pdf-viewer', extra: file);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('파일이 존재하지 않습니다.')),
      );
    }
  }

  Future<void> _deleteEntity(FileSystemEntity entity) async {
    if (await entity.exists()) {
      await entity.delete(recursive: true);
      await _loadFolders();
      await _loadPdfPaths();
      _searchPdfs();
    }
  }

  Future<void> _renameEntity(FileSystemEntity entity) async {
    final oldName = entity.path.split('/').last;
    final controller = TextEditingController(text: oldName);

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('이름 변경'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: '새 이름'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('취소')),
          TextButton(
            onPressed: () async {
              final newName = controller.text.trim();
              if (newName.isNotEmpty && newName != oldName) {
                final newPath = '${entity.parent.path}/$newName';
                await entity.rename(newPath);
                await _loadFolders();
                await _loadPdfPaths();
                await _savePdfPaths();
                _searchPdfs();
              }
              Navigator.pop(context);
            },
            child: const Text('확인'),
          )
        ],
      ),
    );
  }

  Future<void> _moveFileToFolder(File file) async {
    final folderNames = _folders.map((f) => f.path.split('/').last).toList();
    String? selectedFolder;

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('폴더 선택'),
        content: DropdownButton<String>(
          value: selectedFolder,
          hint: const Text('이동할 폴더 선택'),
          isExpanded: true,
          items: folderNames.map((name) => DropdownMenuItem(value: name, child: Text(name))).toList(),
          onChanged: (value) {
            selectedFolder = value;
            Navigator.pop(context);
          },
        ),
      ),
    );

    if (selectedFolder != null) {
      final newPath = '${(await getApplicationDocumentsDirectory()).path}/$selectedFolder/${file.path.split('/').last}';
      await file.rename(newPath);
      await _loadFolders();
      await _loadPdfPaths();
      _searchPdfs();
    }
  }

  Future<void> _createFolder() async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('새 폴더 생성'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: '폴더 이름'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('취소')),
          TextButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/$name');
                if (!await dir.exists()) await dir.create();
                await _loadFolders();
              }
              Navigator.pop(context);
            },
            child: const Text('생성'),
          )
        ],
      ),
    );
  }

  Future<void> _loadFolders() async {
    final base = await getApplicationDocumentsDirectory();
    final items = base.listSync().whereType<Directory>().toList();
    setState(() => _folders = items);
  }

  void _searchPdfs() async {
    final q = _searchQuery.toLowerCase();
    final files = <File>[];
    files.addAll(_pdfFiles);
    for (final f in _folders) {
      files.addAll(f.listSync().whereType<File>().where((e) => e.path.endsWith('.pdf')));
    }
    setState(() => _searchResults = files.where((f) => f.path.toLowerCase().contains(q)).toList());
  }

  Widget _entityActionMenu(FileSystemEntity entity) => PopupMenuButton<int>(
    onSelected: (v) {
      if (v == 0) _renameEntity(entity);
      if (v == 1 && entity is File) _moveFileToFolder(entity);
      if (v == 2) _deleteEntity(entity);
    },
    itemBuilder: (_) => [
      const PopupMenuItem(value: 0, child: Text('이름 변경')),
      const PopupMenuItem(value: 1, child: Text('폴더로 이동')),
      const PopupMenuItem(value: 2, child: Text('삭제')),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final displayFiles = _searchQuery.isNotEmpty ? _searchResults : _pdfFiles;
    return Scaffold(
      appBar: AppBar(
        title: const Text('A.P.T', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(icon: const Icon(Icons.create_new_folder_outlined), onPressed: _createFolder),
          IconButton(icon: const Icon(Icons.upload_file), onPressed: _pickPDF),
          IconButton(icon: Icon(_isGridView ? Icons.list : Icons.grid_view), onPressed: () => setState(() => _isGridView = !_isGridView)),
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (_) => Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom,
                  left: 16,
                  right: 16,
                  top: 16,
                ),
                child: TextField(
                  autofocus: true,
                  decoration: const InputDecoration(hintText: '파일 이름 검색', border: OutlineInputBorder()),
                  onChanged: (v) {
                    setState(() {
                      _searchQuery = v;
                    });
                    _searchPdfs();
                  },
                ),
              ),
            ),
          ),
        ],
      ),
      body: GridView.count(
        crossAxisCount: 6,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          ..._folders.map((folder) {
            final name = folder.path.split('/').last;
            return GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FolderViewScreen(folder: folder))),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.folder, size: 48, color: Colors.lightBlueAccent),
                  const SizedBox(height: 4),
                  Text(name, overflow: TextOverflow.ellipsis, maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  _entityActionMenu(folder),
                ],
              ),
            );
          }),
          ...displayFiles.map((file) {
            final name = file.path.split('/').last;
            return GestureDetector(
              onTap: () => _openPDF(file),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.picture_as_pdf, size: 48, color: Colors.redAccent),
                  const SizedBox(height: 4),
                  Text(name, overflow: TextOverflow.ellipsis, maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 2),
                  _entityActionMenu(file),
                ],
              ),
            );
          }),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _pickPDF,
        child: const Icon(Icons.add),
      ),
    );
  }
}