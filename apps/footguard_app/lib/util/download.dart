/// Save bytes as a file. On the web this triggers a browser download; elsewhere it returns false
/// (the caller then uses the bytes directly, e.g. uploads them to the ML lab).
library;

export 'download_stub.dart' if (dart.library.js_interop) 'download_web.dart';
