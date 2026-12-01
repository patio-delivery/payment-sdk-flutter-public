// Punto de entrada del módulo web: publica `window.NexusPayments` con la
// lógica del SDK (sin pantallas). La web dibuja; el SDK hace el trabajo.
//
//   const nexus = NexusPayments.create({ baseUrl, apiKey, acceptCash });
//   const methods = await nexus.getPaymentMethods(); // lo activo en el backend
//   const qr = await nexus.generateQr({ orderId, amount, description });
//   const stop = nexus.watchStatus(orderId, { onStatus, onError, onDone });
//
// Tipos para TypeScript: ../nexus-payments.d.ts

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:nexus_payments_web/src/demo_adapter.dart';
import 'package:payment_sdk_flutter/payment_sdk_core.dart';

/// Versión del SDK con que se compiló, visible como `NexusPayments.version`
/// (tool/build.sh la toma del pubspec del SDK).
const _version = String.fromEnvironment('NEXUS_SDK_VERSION', defaultValue: 'dev');

void main() {
  final api = JSObject();
  api['version'] = _version.toJS;
  api['create'] = _create.toJS;
  globalContext['NexusPayments'] = api;
}

extension type _CreateOptions._(JSObject _) implements JSObject {
  external String? get baseUrl;
  external String? get apiKey;
  external bool? get demo;
  external num? get demoPaidAfterMs;
  external bool? get logging;
  external num? get timeoutMs;
  external bool? get acceptCash;
  external JSArray<JSString>? get demoMethods;
}

extension type _CashRequest._(JSObject _) implements JSObject {
  external String get orderId;
  external num get amount;
  external String? get description;
}

extension type _QrRequest._(JSObject _) implements JSObject {
  external String get orderId;
  external num get amount;
  external String? get description;
  external num? get expiresInMs;
}

extension type _WatchHandlers._(JSObject _) implements JSObject {
  external JSFunction? get onStatus;
  external JSFunction? get onError;
  external JSFunction? get onDone;
}

extension type _WatchOptions._(JSObject _) implements JSObject {
  external num? get intervalMs;
  external num? get timeoutMs;
}

/// `NexusPayments.create(options)`: un cliente del SDK.
JSObject _create(_CreateOptions options) {
  final demo = options.demo ?? false;
  final PaymentSdk payments;
  try {
    payments = PaymentSdk(
      config: PaymentSdkConfig(
        // En demo no se llama a ninguna URL real.
        baseUrl: options.baseUrl ?? (demo ? 'https://demo.invalid/api' : ''),
        apiKey: options.apiKey ?? (demo ? 'demo' : ''),
        enableLogging: options.logging ?? false,
        timeout: options.timeoutMs == null
            ? const Duration(seconds: 30)
            : Duration(milliseconds: options.timeoutMs!.toInt()),
      ),
      httpClientAdapter: demo
          ? DemoAdapter(
              paidAfter: Duration(
                milliseconds: (options.demoPaidAfterMs ?? 8000).toInt(),
              ),
              methods: options.demoMethods?.toDart
                      .map((code) => code.toDart)
                      .toList() ??
                  DemoAdapter.defaultMethods,
            )
          : null,
    );
  } on ArgumentError catch (e) {
    // Un error lanzado desde aquí llegaría a JavaScript envuelto por dart2js,
    // sin su nombre: se devuelve un cliente cuyas llamadas rechazan con él.
    return _failedClient(_jsError('ConfigError', '${e.name}: ${e.message}'));
  }

  final acceptCash = options.acceptCash ?? false;
  final client = JSObject();

  // Los métodos que se ofrecen, con la misma regla que el tótem: los que el
  // backend tiene activos para la cuenta y el SDK sabe cobrar; efectivo solo
  // con `acceptCash`; tarjeta nunca (un navegador no llega al POS).
  client['getPaymentMethods'] = (() => _promise(() async {
        final methods = PaymentMethodInfo.offered(
          await payments.getPaymentMethods(),
          acceptsCash: acceptCash,
          hasCardTerminal: false,
        );
        return [for (final m in methods) _methodToJs(m)].toJS;
      })).toJS;

  client['createCashPayment'] = ((_CashRequest request) => _promise(() async {
        if (!acceptCash) {
          throw const ValidationException(
            'Cash is off: create the client with acceptCash: true',
          );
        }
        final cash = await payments.createCashPayment(
          orderId: request.orderId,
          amount: request.amount,
          description: request.description ?? '',
        );
        return _cashToJs(cash);
      })).toJS;

  client['getCashStatus'] = ((String orderId) => _promise(() async {
        final status = await payments.getCashPaymentStatus(orderId);
        return status.value.toJS;
      })).toJS;

  client['generateQr'] = ((_QrRequest request) => _promise(() async {
        final expiresInMs = request.expiresInMs;
        final qr = await payments.generateQr(
          orderId: request.orderId,
          amount: request.amount,
          description: request.description ?? '',
          // Sin él, el QR vale `defaultQrExpiration` (24 h) en el proveedor.
          dueDate: expiresInMs == null
              ? null
              : DateTime.now().add(Duration(milliseconds: expiresInMs.toInt())),
        );
        return _qrToJs(qr);
      })).toJS;

  client['getStatus'] = ((String orderId) => _promise(() async {
        final status = await payments.getPaymentStatus(orderId);
        return status.value.toJS;
      })).toJS;

  client['watchStatus'] =
      ((String orderId, _WatchHandlers handlers, [_WatchOptions? options]) {
    final subscription = payments
        .watchPaymentStatus(
          orderId,
          interval: Duration(
            milliseconds: (options?.intervalMs ?? 3000).toInt(),
          ),
          timeout: Duration(
            milliseconds: (options?.timeoutMs ?? 15 * 60 * 1000).toInt(),
          ),
        )
        .listen(
          (status) => handlers.onStatus?.callAsFunction(null, status.value.toJS),
          onError: (Object error) =>
              handlers.onError?.callAsFunction(null, _errorToJs(error)),
          onDone: () => handlers.onDone?.callAsFunction(),
        );
    // Devuelve la función para dejar de escuchar.
    return (() {
      unawaited(subscription.cancel());
    }).toJS;
  }).toJS;

  client['dispose'] = payments.dispose.toJS;
  return client;
}

/// Un cliente que no puede trabajar (configuración inválida): cada llamada
/// rechaza con [error] y `watchStatus` lo informa por `onError` y termina.
JSObject _failedClient(JSObject error) {
  JSPromise<JSAny?> rejected() => JSPromise<JSAny?>(
        (JSFunction resolve, JSFunction reject) {
          reject.callAsFunction(null, error);
        }.toJS,
      );

  final client = JSObject();
  client['getPaymentMethods'] = rejected.toJS;
  client['createCashPayment'] = ((JSAny? _) => rejected()).toJS;
  client['getCashStatus'] = ((JSAny? _) => rejected()).toJS;
  client['generateQr'] = ((JSAny? _) => rejected()).toJS;
  client['getStatus'] = ((JSAny? _) => rejected()).toJS;
  client['watchStatus'] =
      ((JSAny? _, _WatchHandlers handlers, [JSAny? options]) {
    handlers.onError?.callAsFunction(null, error);
    handlers.onDone?.callAsFunction();
    return (() {}).toJS;
  }).toJS;
  client['dispose'] = (() {}).toJS;
  return client;
}

/// Ejecuta [body] y lo entrega como Promise; los errores del SDK llegan como
/// objetos `{ name, message, statusCode, retryable }`.
JSPromise<JSAny?> _promise(Future<JSAny?> Function() body) {
  return JSPromise<JSAny?>((JSFunction resolve, JSFunction reject) {
    body().then(
      (value) => resolve.callAsFunction(null, value),
      onError: (Object error) => reject.callAsFunction(null, _errorToJs(error)),
    );
  }.toJS);
}

JSObject _qrToJs(QrPayment qr) {
  final raw = qr.qrImageBase64.split(',').last.replaceAll(RegExp(r'\s'), '');
  final out = JSObject();
  out['paymentId'] = qr.paymentId.toJS;
  out['status'] = qr.status.value.toJS;
  out['qrImageBase64'] = raw.toJS;
  // Lista para <img src={qr.qrDataUrl} />.
  out['qrDataUrl'] = (raw.isEmpty ? null : 'data:image/png;base64,$raw')?.toJS;
  out['dueDate'] = qr.dueDate?.toJS;
  return out;
}

JSObject _methodToJs(PaymentMethodInfo method) {
  final out = JSObject();
  out['code'] = method.code.toJS;
  out['name'] = method.name.toJS;
  out['description'] = method.description?.toJS;
  out['iconUrl'] = method.iconUrl?.toJS;
  out['currency'] = method.currency?.toJS;
  out['position'] = method.position.toJS;
  out['isQr'] = method.isQr.toJS;
  out['isCash'] = method.isCash.toJS;
  return out;
}

JSObject _cashToJs(CashPayment cash) {
  final out = JSObject();
  out['code'] = cash.code.toJS;
  out['orderId'] = cash.orderId.toJS;
  out['amount'] = cash.amount.toJS;
  out['status'] = cash.status.value.toJS;
  out['currency'] = cash.currency?.toJS;
  out['description'] = cash.description?.toJS;
  out['createdAt'] = cash.createdAt?.toIso8601String().toJS;
  return out;
}

/// Nombres estables (el código compilado acorta los nombres de las clases).
String _errorName(PaymentSdkException e) => switch (e) {
      RequestTimeoutException() => 'RequestTimeoutException',
      NetworkException() => 'NetworkException',
      AuthenticationException() => 'AuthenticationException',
      ValidationException() => 'ValidationException',
      PaymentNotFoundException() => 'PaymentNotFoundException',
      ProviderException() => 'ProviderException',
      RateLimitException() => 'RateLimitException',
      BackendException() => 'BackendException',
      StatusWatchTimeoutException() => 'StatusWatchTimeoutException',
      CardTerminalException() => 'CardTerminalException',
    };

JSObject _errorToJs(Object error) {
  if (error is PaymentSdkException) {
    final out = _jsError(_errorName(error), error.message);
    out['statusCode'] = error.statusCode?.toJS;
    out['retryable'] = error.isRetryable.toJS;
    return out;
  }
  return _jsError('UnexpectedError', '$error');
}

JSObject _jsError(String name, String message) {
  final out = JSObject();
  out['name'] = name.toJS;
  out['message'] = message.toJS;
  out['retryable'] = false.toJS;
  return out;
}
