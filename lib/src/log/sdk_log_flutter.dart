import 'package:flutter/foundation.dart' show debugPrint;

/// Flutter apps: `debugPrint`, so tests and apps can redirect it.
void sdkLog(String message) => debugPrint(message);
