import 'dart:io' show HttpException;

/// The connection opened and then closed without a full answer: the POS (or
/// the service) took the request. A connection that never opened fails
/// with a `SocketException` instead.
bool connectionOpened(Object? error) => error is HttpException;
