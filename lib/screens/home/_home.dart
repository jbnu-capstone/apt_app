// ignore_for_file: use_build_context_synchronously

import 'dart:convert';
import 'dart:io';

import 'package:apt/_providers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';

import 'folder_view_screen.dart';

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
  bool _isSelectionMode = false;
  final Set<String> _selectedItems = {};

  @override
  void initState() {
    super.initState();
    _loadPdfPaths();
    _loadFolders();
  }

  /// ────────────────────────────────────────────────
  /// 각 셀 우측 하단 `…` 메뉴
  Widget _entityActionMenu(FileSystemEntity entity) {
    return PopupMenuButton<int>(
      onSelected: (v) {
        if (v == 0) _renameEntity(entity);
        if (v == 1 && entity is File) _moveEntity(entity);
        if (v == 2) _deleteEntity(entity);
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 0, child: Text('이름 변경')),
        const PopupMenuItem(value: 1, child: Text('이동')),
        const PopupMenuItem(value: 2, child: Text('삭제')),
      ],
      padding: EdgeInsets.zero,
      iconSize: 20,
    );
  }

  /// ────────────────────────────────────────────────
  Future<void> _savePdfPaths() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/pdf_list.json');
    final paths = _pdfFiles.map((f) => f.path).toList();
    await file.writeAsString(jsonEncode(paths));
  }

  Future<void> _loadPdfPaths() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/pdf_list.json');
    if (!await file.exists()) return;
    final content = await file.readAsString();
    final paths = List<String>.from(jsonDecode(content));
    setState(() {
      _pdfFiles = paths.map((p) => File(p)).where((f) => f.existsSync()).toList();
    });
  }

  Future<void> _loadFolders() async {
    final base = await getApplicationDocumentsDirectory();
    setState(() {
      _folders = base.listSync().whereType<Directory>().toList();
    });
  }

  Future<void> _pickPDF() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf']);
    if (res == null || res.files.single.path == null) return;
    final src = File(res.files.single.path!);
    final ts  = DateTime.now().millisecondsSinceEpoch;
    final dstDir = await getApplicationDocumentsDirectory();
    final dst   = await src.copy('${dstDir.path}/${ts}_${src.uri.pathSegments.last}');
    setState(() => _pdfFiles.insert(0, dst));
    await _savePdfPaths();
    context.go('/score', extra: dst);
  }

  void _openPDF(File f) {
    ref.read(currentScoreFileP.notifier).state = f;
    ref.read(currentTabIdP.notifier).state    = 'score';
    context.go('/score', extra: f);
  }

  Future<void> _deleteEntity(FileSystemEntity e) async {
    if (!await e.exists()) return;
    await e.delete(recursive: true);
    await _loadFolders();
    await _loadPdfPaths();
  }

  Future<void> _renameEntity(FileSystemEntity e) async {
    final oldPath = e.path;
    final oldName = oldPath.split(Platform.pathSeparator).last;
    final ctl = TextEditingController(text: oldName);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('이름 변경'),
        content: TextField(controller: ctl, decoration: const InputDecoration(hintText: '새 이름')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('취소')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true),  child: const Text('확인')),
        ],
      ),
    );
    if (confirmed != true) return;

    final newName = ctl.text.trim();
    if (newName.isEmpty || newName == oldName) return;
    final newPath = '${e.parent.path}/$newName';

    // 실제로 파일/폴더 이름 변경
    final renamed = await e.rename(newPath);

    // **PDF 파일을 바꾼 경우** 리스트와 json 저장소도 갱신
    if (renamed is File) {
      setState(() {
        _pdfFiles = _pdfFiles.map((f) {
          return f.path == oldPath ? File(renamed.path) : f;
        }).toList();
      });
      await _savePdfPaths();
    }

    // 폴더 목록도 다시 로드
    await _loadFolders();
  }


  Future<void> _moveEntity(FileSystemEntity e) async {
    final folderNames = _folders.map((d) => d.path.split(Platform.pathSeparator).last).toList();
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) {
        String? sel;
        return AlertDialog(
          title: const Text('이동할 폴더 선택'),
          content: StatefulBuilder(
            builder: (_, setSt) => DropdownButton<String>(
              isExpanded: true,
              value: sel,
              hint: const Text('폴더 선택'),
              items: folderNames.map((n) => DropdownMenuItem(value: n, child: Text(n))).toList(),
              onChanged: (v) => setSt(() => sel = v),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(),    child: const Text('취소')),
            TextButton(onPressed: () => Navigator.of(ctx).pop(sel), child: const Text('확인')),
          ],
        );
      },
    );
    if (picked == null) return;
    final base = (await getApplicationDocumentsDirectory()).path;
    final name = e.path.split(Platform.pathSeparator).last;
    final dest = '$base/$picked/$name';
    if (await FileSystemEntity.isDirectory(e.path)) {
      await Directory(e.path).rename(dest);
    } else {
      await File(e.path).rename(dest);
    }
    await _loadFolders();
    await _loadPdfPaths();
  }

  /// 선택 모드에서 “체크된” 항목들 일괄 삭제
  Future<void> _deleteSelected() async {
    // 다이얼로그 띄우고 확인 → _selectedItems 에 있는 path 들을 순회하며 삭제
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('삭제 확인'),
        content: Text('${_selectedItems.length}개 항목을 삭제하시겠습니까?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('취소')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true),  child: const Text('삭제')),
        ],
      ),
    );
    if (confirmed != true) return;
    for (final path in _selectedItems) {
      final e = FileSystemEntity.typeSync(path) == FileSystemEntityType.directory
        ? Directory(path)
        : File(path);
      if (await e.exists()) await e.delete(recursive: true);
    }
    _selectedItems.clear();
    await _loadFolders();
    await _loadPdfPaths();
  }
    
  /// ────────────────────────────────────────────────
  /// 선택 모드에서 “체크된” 항목들 일괄 이동
  Future<void> _moveSelected() async {
    final folderNames = _folders.map((d) => d.path.split(Platform.pathSeparator).last).toList();
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) {
        String? sel;
        return AlertDialog(
          title: const Text('이동할 폴더 선택'),
          content: StatefulBuilder(
            builder: (_, setSt) => DropdownButton<String>(
              isExpanded: true,
              value: sel,
              hint: const Text('폴더 선택'),
              items: folderNames
                .map((n) => DropdownMenuItem(value: n, child: Text(n)))
                .toList(),
              onChanged: (v) => setSt(() => sel = v),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(),    child: const Text('취소')),
            TextButton(onPressed: () => Navigator.of(ctx).pop(sel), child: const Text('확인')),
          ],
        );
      },
    );
    if (picked == null) return;

    final base = (await getApplicationDocumentsDirectory()).path;
    for (final path in _selectedItems) {
      final name = path.split(Platform.pathSeparator).last;
      final dest = '$base/$picked/$name';
      if (await FileSystemEntity.isDirectory(path)) {
        await Directory(path).rename(dest);
      } else {
        await File(path).rename(dest);
      }
    }
    _selectedItems.clear();
    await _loadFolders();
    await _loadPdfPaths();
  }



  Future<void> _createFolder() async {
    final ctl = TextEditingController();
    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('새 폴더 생성'),
        content: TextField(controller: ctl, decoration: const InputDecoration(hintText: '폴더 이름')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('취소')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true),  child: const Text('생성')),
        ],
      ),
    );
    if (created != true) return;
    final name = ctl.text.trim();
    if (name.isEmpty) return;
    final baseDir = await getApplicationDocumentsDirectory();
    final d = Directory('${baseDir.path}/$name');
    if (!await d.exists()) await d.create();
    await _loadFolders();
  }

  /// ────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final display = _searchQuery.isEmpty ? _pdfFiles : _searchResults;
    return Scaffold(
      appBar: AppBar(
        title: const Text('문서', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(_isSelectionMode
              ? Icons.check_box
              : Icons.check_box_outline_blank),
            tooltip: '선택',
            onPressed: () => setState(() {
              _isSelectionMode = !_isSelectionMode;
              if (!_isSelectionMode) _selectedItems.clear();
            }),
          ),
          IconButton(
            icon: const Icon(Icons.create_new_folder_outlined),
            tooltip: '새 폴더 생성',
            onPressed: _createFolder,
          ),
          IconButton(icon: const Icon(Icons.upload_file),         onPressed: _pickPDF),
          if (_isSelectionMode) ... [
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: '선택 항목 삭제',
              onPressed: _deleteSelected,
            ),
            IconButton(
              icon: const Icon(Icons.drive_file_move_outline),
              tooltip: '선택 항목 이동',
              onPressed: _moveSelected,
            ),
          ],
          IconButton(
            icon: Icon(_isGridView ? Icons.list : Icons.grid_view),
            onPressed: () => setState(() => _isGridView = !_isGridView),
          ),
          IconButton(icon: const Icon(Icons.search), onPressed: () {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (_) => Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom,
                  left: 16, right: 16, top: 16,
                ),
                child: TextField(
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: '파일 이름 검색',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) {
                    setState(() => _searchQuery = v);
                    _searchPdfs();
                  },
                ),
              ),
            );
          }),
        ],
      ),
      body: GridView.count(
        padding: const EdgeInsets.all(8),
        crossAxisCount: 6,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 8 / 11, // 너비:높이 = 8:11
        children: [
          // 1) 항상 첫 칸: 업로드 버튼
          GestureDetector(
            onTap: _pickPDF,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.blue, width: 2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Center(child: Icon(Icons.add, size: 32, color: Colors.blue)),
            ),
          ),

          // 2) 폴더들
          for (final dir in _folders)
            Container(
              width: double.infinity,
              height: double.infinity, 
              alignment: Alignment.center,
              child: Stack(
                children: [
                  GestureDetector(
                    onTap: () {
                      if (_isSelectionMode) {
                        setState(() {
                          final id = dir.path;
                          _selectedItems.contains(id)
                              ? _selectedItems.remove(id)
                              : _selectedItems.add(id);
                        });
                      } else {
                        Navigator.push(context,
                          MaterialPageRoute(builder: (_) => FolderViewScreen(folder: dir)),
                        );
                      }
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.max,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.folder, size: 48, color: Colors.lightBlueAccent),
                        const SizedBox(height: 4),
                        Text(
                          dir.path.split(Platform.pathSeparator).last,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        _entityActionMenu(dir),
                      ],
                    ),
                  ),
                  // Checkbox 표시
                  if (_isSelectionMode)
                    Positioned(
                      top: 0, right: 0,
                      child: Checkbox(
                        visualDensity: VisualDensity.compact,
                        value: _selectedItems.contains(dir.path),
                        onChanged: (v) => setState(() {
                          if (v! )
                            _selectedItems.add(dir.path);
                          else
                            _selectedItems.remove(dir.path);
                        }),
                      ),
                    ),
                ],
              ),
            ),

          // 3) PDF 파일들
          for (final f in display)
            Container(
              width: double.infinity,
              height: double.infinity,
              alignment: Alignment.center,
              child: Stack(
                children: [
                  GestureDetector(
                    onTap: () {
                      if (_isSelectionMode) {
                        setState(() {
                          final id = f.path;
                          _selectedItems.contains(id)
                              ? _selectedItems.remove(id)
                              : _selectedItems.add(id);
                        });
                      } else {
                        _openPDF(f);
                      }
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.max,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.picture_as_pdf, size: 48, color: Colors.redAccent),
                        const SizedBox(height: 4),
                        Text(
                          f.path.split(Platform.pathSeparator).last,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 2),
                        _entityActionMenu(f),
                      ],
                    ),
                  ),
                  // Checkbox 표시
                  if (_isSelectionMode)
                    Positioned(
                      top: 0, right: 0,
                      child: Checkbox(
                        visualDensity: VisualDensity.compact,
                        value: _selectedItems.contains(f.path),
                        onChanged: (v) => setState(() {
                          if (v! )
                            _selectedItems.add(f.path);
                          else
                            _selectedItems.remove(f.path);
                        }),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _searchPdfs() async {
    final q = _searchQuery.toLowerCase();
    final all = <File>[]..addAll(_pdfFiles);
    for (final d in _folders) {
      all.addAll(d
        .listSync()
        .whereType<File>()
        .where((f) => f.path.toLowerCase().endsWith('.pdf')));
    }
    setState(() => _searchResults = all.where((f) => f.path.toLowerCase().contains(q)).toList());
  }
}
