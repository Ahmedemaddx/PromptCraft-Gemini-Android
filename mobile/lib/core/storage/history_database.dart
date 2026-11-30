/// SQLite-backed Prompt History & Favorites Repository with Disk Thumbnails.
library;

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../constants/app_constants.dart';

class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.prompt,
    required this.kind,
    required this.mode,
    required this.platform,
    required this.model,
    required this.identityNotes,
    required this.thumbName,
    required this.favorite,
    required this.createdAtMs,
  });

  final String id;
  final String prompt;

  /// Either 'extract' or 'fusion'
  final String kind;
  final String mode;
  final String platform;
  final String model;
  final String identityNotes;
  final String thumbName;
  final bool favorite;
  final int createdAtMs;

  bool get isFusion => kind == 'fusion';

  HistoryEntry copyWith({bool? favorite}) {
    return HistoryEntry(
      id: id,
      prompt: prompt,
      kind: kind,
      mode: mode,
      platform: platform,
      model: model,
      identityNotes: identityNotes,
      thumbName: thumbName,
      favorite: favorite ?? this.favorite,
      createdAtMs: createdAtMs,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'prompt': prompt,
        'kind': kind,
        'mode': mode,
        'platform': platform,
        'model': model,
        'identity_notes': identityNotes,
        'thumb_name': thumbName,
        'favorite': favorite ? 1 : 0,
        'created_at_ms': createdAtMs,
      };

  factory HistoryEntry.fromMap(Map<String, Object?> map) {
    return HistoryEntry(
      id: map['id']?.toString() ?? '',
      prompt: map['prompt']?.toString() ?? '',
      kind: map['kind']?.toString() ?? 'extract',
      mode: map['mode']?.toString() ?? PromptMode.exactReplica.id,
      platform: map['platform']?.toString() ?? TargetPlatformPreset.geminiApp.id,
      model: map['model']?.toString() ?? defaultModel,
      identityNotes: map['identity_notes']?.toString() ?? '',
      thumbName: map['thumb_name']?.toString() ?? '',
      favorite: (map['favorite'] as int? ?? 0) == 1,
      createdAtMs: map['created_at_ms'] as int? ?? 0,
    );
  }
}

class HistoryDatabase {
  Database? _db;
  Directory? _thumbsDir;
  final Random _rng = Random.secure();

  Future<Database> _database() async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, 'promptcraft_history.db');

    _db = await openDatabase(
      fullPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE history (
            id TEXT PRIMARY KEY,
            prompt TEXT NOT NULL,
            kind TEXT NOT NULL,
            mode TEXT NOT NULL,
            platform TEXT NOT NULL,
            model TEXT NOT NULL,
            identity_notes TEXT NOT NULL,
            thumb_name TEXT NOT NULL,
            favorite INTEGER NOT NULL DEFAULT 0,
            created_at_ms INTEGER NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_history_created ON history (created_at_ms DESC)',
        );
      },
    );
    return _db!;
  }

  Future<Directory> _ensureThumbsDir() async {
    if (_thumbsDir != null) return _thumbsDir!;
    final docDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docDir.path, 'thumbs'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _thumbsDir = dir;
    return dir;
  }

  String _generateId() {
    final ts = DateTime.now().millisecondsSinceEpoch.toRadixString(16);
    final rand = _rng.nextInt(0xFFFFFF).toRadixString(16).padLeft(6, '0');
    return '${ts}_$rand';
  }

  Future<String> thumbsDirectoryPath() async {
    final dir = await _ensureThumbsDir();
    return dir.path;
  }

  Future<File?> resolveThumbFile(String thumbName) async {
    if (thumbName.isEmpty) return null;
    final dir = await _ensureThumbsDir();
    final f = File(p.join(dir.path, thumbName));
    return await f.exists() ? f : null;
  }

  Future<List<HistoryEntry>> getAll() async {
    final db = await _database();
    final rows = await db.query('history', orderBy: 'created_at_ms DESC');
    return rows.map(HistoryEntry.fromMap).toList();
  }

  Future<HistoryEntry> add({
    required String prompt,
    required String kind,
    required String mode,
    required String platform,
    required String model,
    String identityNotes = '',
    Uint8List? thumbnailBytes,
  }) async {
    final db = await _database();
    final id = _generateId();
    var thumbName = '';

    if (thumbnailBytes != null && thumbnailBytes.isNotEmpty) {
      try {
        final dir = await _ensureThumbsDir();
        thumbName = '$id.jpg';
        await File(p.join(dir.path, thumbName))
            .writeAsBytes(thumbnailBytes, flush: true);
      } catch (_) {
        thumbName = '';
      }
    }

    final entry = HistoryEntry(
      id: id,
      prompt: prompt.trim(),
      kind: kind,
      mode: mode,
      platform: platform,
      model: model,
      identityNotes: identityNotes.trim(),
      thumbName: thumbName,
      favorite: false,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );

    await db.insert(
      'history',
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    await _enforceRetentionLimit(db);
    return entry;
  }

  Future<void> _enforceRetentionLimit(Database db) async {
    final rows = await db.query(
      'history',
      columns: <String>['id', 'favorite', 'thumb_name'],
      orderBy: 'created_at_ms DESC',
    );
    if (rows.length <= maxHistoryItems) return;

    var keptCount = 0;
    for (final row in rows) {
      final isFav = (row['favorite'] as int? ?? 0) == 1;
      if (keptCount < maxHistoryItems || isFav) {
        keptCount++;
      } else {
        final id = row['id']?.toString() ?? '';
        final thumb = row['thumb_name']?.toString() ?? '';
        await db.delete('history', where: 'id = ?', whereArgs: <Object>[id]);
        await _deleteThumb(thumb);
      }
    }
  }

  Future<void> toggleFavorite(String id, bool newValue) async {
    final db = await _database();
    await db.update(
      'history',
      <String, Object?>{'favorite': newValue ? 1 : 0},
      where: 'id = ?',
      whereArgs: <Object>[id],
    );
  }

  Future<void> deleteById(String id, String thumbName) async {
    final db = await _database();
    await db.delete('history', where: 'id = ?', whereArgs: <Object>[id]);
    await _deleteThumb(thumbName);
  }

  Future<void> restoreEntry(HistoryEntry entry, {Uint8List? thumbBytes}) async {
    final db = await _database();
    if (entry.thumbName.isNotEmpty && thumbBytes != null) {
      final dir = await _ensureThumbsDir();
      await File(p.join(dir.path, entry.thumbName))
          .writeAsBytes(thumbBytes, flush: true);
    }
    await db.insert(
      'history',
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> clearAll({required bool keepFavorites}) async {
    final db = await _database();
    final toRemove = await db.query(
      'history',
      columns: <String>['id', 'thumb_name'],
      where: keepFavorites ? 'favorite = 0' : null,
    );
    for (final row in toRemove) {
      await _deleteThumb(row['thumb_name']?.toString() ?? '');
    }
    if (keepFavorites) {
      await db.delete('history', where: 'favorite = 0');
    } else {
      await db.delete('history');
    }
  }

  Future<void> _deleteThumb(String name) async {
    if (name.isEmpty) return;
    try {
      final dir = await _ensureThumbsDir();
      final f = File(p.join(dir.path, name));
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
  }
}
