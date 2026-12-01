import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Backend simulado para probar sin Nexus Payments ni API key.
///
/// - `GET payment-methods`: los métodos de [methods], como si fueran los
///   activos en la base de datos del backend.
/// - `POST qr` devuelve un QR de ejemplo y `GET qr/status/:order` responde
///   `PENDING` hasta que pasa [paidAfter] desde que se creó, y luego `PAID`.
/// - `POST cash` devuelve un código y `GET cash/status/:order` responde
///   `PENDING` (el efectivo se cobra en caja, no se paga solo).
///
/// Cualquier otra ruta responde 404.
class DemoAdapter implements HttpClientAdapter {
  DemoAdapter({
    this.paidAfter = const Duration(seconds: 8),
    this.methods = defaultMethods,
  });

  /// Lo que tendría activo una cuenta con QR, efectivo y tarjeta.
  static const defaultMethods = ['QR', 'EFECTIVO', 'CARD'];

  static const _names = {
    'QR': 'Pago con QR',
    'EFECTIVO': 'Efectivo en caja',
    'CARD': 'Tarjeta',
  };

  final Duration paidAfter;
  final List<String> methods;
  final Map<String, DateTime> _created = {};
  final Map<String, Map<String, dynamic>> _cash = {};

  /// PNG 1x1: basta para ver dónde va el QR.
  static const demoPng =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final path = options.uri.path;

    if (options.method == 'GET' && path.endsWith('/payment-methods')) {
      return _ok([
        for (final (i, code) in methods.indexed)
          {'code': code, 'name': _names[code] ?? code, 'position': i + 1},
      ]);
    }

    if (options.method == 'POST' && path.endsWith('/cash')) {
      final body = options.data;
      final order = body is Map ? '${body['order']}' : '';
      final cash = _cash.putIfAbsent(order, () => {
            'code': 'EF-DEMO${(_cash.length + 1).toString().padLeft(4, '0')}',
            'order': order,
            'amount': body is Map ? body['amount'] : 0,
            'status': 'PENDING',
            'currency': 'BOB',
            'glosa': body is Map ? body['glosa'] : null,
            'createdAt': DateTime.now().toUtc().toIso8601String(),
          });
      return _ok(cash);
    }

    const cashPrefix = '/cash/status/';
    final cashAt = path.indexOf(cashPrefix);
    if (options.method == 'GET' && cashAt >= 0) {
      final order = Uri.decodeComponent(path.substring(cashAt + cashPrefix.length));
      final cash = _cash[order];
      if (cash == null) {
        return _json(404, {'statusCode': 404, 'message': 'Pago no encontrado'});
      }
      return _ok({'status': cash['status']});
    }

    if (options.method == 'POST' && path.endsWith('/qr')) {
      final body = options.data;
      final order = body is Map ? '${body['order']}' : '';
      _created[order] = DateTime.now();
      return _ok({
        'id_payment': 'demo-$order',
        'imageQR': demoPng,
        'status': 'PENDING',
      });
    }

    const statusPrefix = '/qr/status/';
    final at = path.indexOf(statusPrefix);
    if (options.method == 'GET' && at >= 0) {
      final order = Uri.decodeComponent(path.substring(at + statusPrefix.length));
      final created = _created[order];
      final paid = created != null &&
          DateTime.now().difference(created) >= paidAfter;
      return _ok({'status': paid ? 'PAID' : 'PENDING'});
    }

    return _json(404, {'statusCode': 404, 'message': 'Not found'});
  }

  ResponseBody _ok(Object data) =>
      _json(200, {'data': data, 'ok': true, 'message': 'OK'});

  ResponseBody _json(int status, Object body) => ResponseBody.fromString(
        jsonEncode(body),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}
