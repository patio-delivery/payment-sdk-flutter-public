// Where the SDK writes its logs. In Flutter apps (dart:ui available) it is
// `debugPrint`, as always; in the web module compiled to JavaScript without
// Flutter (nexus_payments_web) it is `print`.
export 'sdk_log_dart.dart' if (dart.library.ui) 'sdk_log_flutter.dart';
