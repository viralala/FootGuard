// Copies the shared translation files into the app bundle.
//
// The source of truth is ../../shared/i18n/{en,hi,mr}.json. Run from apps/footguard_app:
//   dart run tool/sync_i18n.dart
// Add new keys to ALL shared files (en, hi, mr) first, then sync.
import 'dart:io';

void main() {
  const langs = ['en', 'hi', 'mr'];
  for (final l in langs) {
    final src = File('../../shared/i18n/$l.json');
    final dst = File('assets/i18n/$l.json');
    if (!src.existsSync()) {
      stderr.writeln('Missing ${src.path}. Run this from apps/footguard_app.');
      exitCode = 1;
      return;
    }
    dst.parent.createSync(recursive: true);
    src.copySync(dst.path);
    stdout.writeln('synced ${src.path} -> ${dst.path}');
  }
}
