import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class StorageStatus {
  const StorageStatus({required this.today, required this.total, required this.documentBytes});
  final int today;
  final int total;
  final int documentBytes;
}

class LocalStorage {
  static Future<StorageStatus> prepare() async {
    final app = await getApplicationSupportDirectory();
    final root = Directory('${app.path}/alignment_center');
    final pdfs = Directory('${root.path}/pdfs');
    final photos = Directory('${root.path}/photos');
    await pdfs.create(recursive: true);
    await photos.create(recursive: true);
    final referencePdfs = Directory('${root.path}/reference_test_pdfs');
    await referencePdfs.create(recursive: true);

    final db = await openDatabase(
      '${root.path}/reports.sqlite',
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE reports (
            id TEXT PRIMARY KEY NOT NULL,
            created_at_ms INTEGER NOT NULL,
            plate TEXT,
            vehicle TEXT,
            pdf_path TEXT NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX reports_created_at ON reports(created_at_ms)');
      },
    );
    try {
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
      final end = DateTime(now.year, now.month, now.day + 1).millisecondsSinceEpoch;
      final total = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM reports')) ?? 0;
      final today = Sqflite.firstIntValue(await db.rawQuery(
        'SELECT COUNT(*) FROM reports WHERE created_at_ms >= ? AND created_at_ms < ?', [start, end],
      )) ?? 0;
      var bytes = 0;
      for (final folder in [pdfs, photos, referencePdfs]) {
        await for (final entity in folder.list(recursive: true, followLinks: false)) {
          if (entity is File) bytes += await entity.length();
        }
      }
      return StorageStatus(today: today, total: total, documentBytes: bytes);
    } finally {
      await db.close();
    }
  }
}
