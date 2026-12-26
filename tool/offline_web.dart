// Run after flutter build web --release --no-web-resources-cdn.
import 'dart:convert';
import 'dart:io';

void main() {
  final dir = Directory('build/web');
  final index = File('build/web/index.html');
  final bootstrap = File('build/web/flutter_bootstrap.js').readAsStringSync();
  if (!RegExp(r'"useLocalCanvasKit"\s*:\s*true').hasMatch(bootstrap)) {
    throw StateError('Build with --no-web-resources-cdn first.');
  }
  final files =
      dir
          .listSync(recursive: true)
          .whereType<File>()
          .map(
            (f) => f.path.substring(dir.path.length + 1).replaceAll('\\', '/'),
          )
          .where(
            (f) =>
                !f.endsWith('.map') &&
                !f.endsWith('.symbols') &&
                !f.startsWith('.') &&
                f != 'offline.js' &&
                !f.startsWith('canvaskit/'),
          )
          .toList()
        ..sort();
  if (!files.contains('sqlite3.wasm') || !files.contains('sqflite_sw.js')) {
    throw StateError('Missing web SQLite runtime');
  }
  final html = index.readAsStringSync().replaceFirst(
    '// RELEASE_OFFLINE_REGISTRATION',
    """
    if ('serviceWorker' in navigator) {
      navigator.serviceWorker.register('offline.js').catch(console.warn);
    }""",
  );
  index.writeAsStringSync(html);
  // Each deployment installs in a fresh cache before taking over from older tabs.
  final worker = File('tool/offline.js')
      .readAsStringSync()
      .replaceFirst('/*FILE_LIST*/[]', jsonEncode(files))
      .replaceFirst(
        'BUILD_ID',
        DateTime.now().millisecondsSinceEpoch.toString(),
      );
  File('build/web/offline.js').writeAsStringSync(worker);
  stdout.writeln('Offline release ready with ${files.length} app files.');
}
