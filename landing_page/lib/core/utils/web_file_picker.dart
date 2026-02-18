// Cross-platform web-only image picking.
//
// This file conditionally exports an implementation that uses dart:html
// when running on Flutter Web. On mobile/desktop it exports a stub
// implementation so the project still compiles.

export 'web_file_picker_stub.dart'
    if (dart.library.html) 'web_file_picker_web.dart';
