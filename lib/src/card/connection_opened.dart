// Whether a failed request had opened its connection first. Only `dart:io`
// can tell (the browser hides it), hence the conditional import.
export 'connection_opened_stub.dart'
    if (dart.library.io) 'connection_opened_io.dart';
