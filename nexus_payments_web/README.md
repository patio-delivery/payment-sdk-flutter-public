# nexus_payments_web · módulo WEB del SDK

Este módulo es la **versión web** del SDK de Nexus Payments. Toma la lógica de
`payment_sdk_flutter` y la compila a **un archivo JavaScript**
(`nexus-payments.js`), que puede usar cualquier web (React, Next.js o HTML
plano). Ese archivo no incluye Flutter ni pantallas.

```text
payment_sdk_flutter (un solo SDK)
 ├── pantallas Flutter (widgets)   → tótem y apps Flutter
 └── lógica (payment_sdk_core.dart) ─► nexus_payments_web ─► nexus-payments.js ─► web
```

La lógica es la misma en los dos lados: generar el QR, consultar el estado,
seguirlo hasta el resultado final, los tiempos y los errores. En la web, la
interfaz la dibuja la propia página.

## Compilar

```bash
nexus_payments_web/tool/build.sh
# → nexus_payments_web/dist/nexus-payments.js  (~290 KB)
# → nexus_payments_web/dist/nexus-payments.d.ts (tipos TypeScript)
# → nexus_payments_web/npm/patio-delivery-nexus-payments-<versión>.tgz (paquete npm)
```

Requiere la versión de Flutter fijada con FVM en el repositorio (`.fvmrc`) y
`npm`. `dist/` y el `.tgz` no se versionan: son el resultado de compilar.

## Instalar

Cada tag del SDK (`v0.X.Y`) publica, con GitHub Actions, un Release con
`nexus-payments.js`, `nexus-payments.d.ts` y el paquete npm
`@patio-delivery/nexus-payments` (`.tgz`) con la misma versión.

**Con npm (recomendado).** Se instala desde la URL del release, sin cuenta de
npm, y la versión queda fija en tu `package.json`:

```bash
npm install https://github.com/patio-delivery/payment-sdk-flutter-public/releases/download/v0.7.0/patio-delivery-nexus-payments-0.7.0.tgz
```

```ts
// Solo en el navegador: import() dentro de código de cliente.
const { NexusPayments } = await import("@patio-delivery/nexus-payments");
```

Los tipos vienen en el paquete.

**Con un `<script>`.** La última versión siempre está en:

```text
https://github.com/patio-delivery/payment-sdk-flutter-public/releases/latest/download/nexus-payments.js
```

GitHub no sirve ese archivo como script para el navegador, así que cada web
lo descarga desde su servidor y lo entrega ella misma (conviene guardar una
copia por si GitHub no responde).

En los dos casos, `NexusPayments.version` dice qué versión corre.

## Usar

```html
<script src="/nexus-payments.js"></script>
```

```ts
const nexus = window.NexusPayments!.create({
  baseUrl: `${location.origin}/nexus/api`, // ruta propia; ver "Seguridad"
  apiKey: "session",
});

const qr = await nexus.generateQr({ orderId: "VENTA-1", amount: 150, description: "Entradas" });
// <img src={qr.qrDataUrl} />

const stop = nexus.watchStatus("VENTA-1", {
  onStatus: (s) => { if (s === "PAID") { /* emitir boletos */ } },
  onError: (e) => console.warn(e.name, e.message),
  onDone: () => {},
});
// stop() deja de consultar (p. ej. al cerrar la pantalla)
```

| Función | Qué hace |
|---|---|
| `NexusPayments.create(opciones)` | Crea un cliente. Opciones: `baseUrl`, `apiKey`, `acceptCash`, `demo`, `demoPaidAfterMs`, `demoMethods`, `logging`, `timeoutMs`. |
| `getPaymentMethods()` | Los métodos a mostrar (ver "Qué métodos se muestran"). |
| `createCashPayment({orderId, amount, description})` | `POST /cash`, requiere `acceptCash`. Devuelve `{code, orderId, amount, status…}`; el cliente paga en caja con `code`. |
| `getCashStatus(orderId)` | `GET /cash/status/:order`. |
| `generateQr({orderId, amount, description})` | `POST /qr`. Devuelve `{paymentId, status, qrImageBase64, qrDataUrl, dueDate}`. |
| `getStatus(orderId)` | `GET /qr/status/:order`. Devuelve `"PENDING"`, `"PAID"`, `"ERROR"`, `"EXPIRED"`… |
| `watchStatus(orderId, handlers, {intervalMs, timeoutMs})` | Consulta cada 3 s hasta un estado final. Devuelve la función para cortar. |
| `dispose()` | Cierra el cliente. |

Los errores son objetos `{ name, message, statusCode, retryable }`, con los
mismos tipos que el SDK (`ValidationException`, `NetworkException`…). Los
tipos completos para TypeScript están en `nexus-payments.d.ts`.

**Modo demo:** con `create({ demo: true })` el módulo usa un backend simulado.
El QR se crea al instante y figura `PAID` a los 8 s. Sirve para armar la
pantalla sin Nexus.

## Qué métodos se muestran (igual que en el tótem)

`getPaymentMethods()` aplica la misma regla que las pantallas del tótem
(`PaymentMethodInfo.offered` en el SDK, que usan los dos):

1. Nexus Payments dice qué métodos tiene **activos** la cuenta y en qué
   orden.
2. Solo quedan los que el SDK sabe cobrar. Un método nuevo (p. ej.
   `TRANSFER`) se oculta hasta que una versión del SDK lo soporte.
3. **EFECTIVO** aparece solo si la web lo acepta (`acceptCash: true`), igual
   que el tótem con `onCashPayment`.
4. **CARD** nunca aparece en la web: un navegador no llega al POS.

| Activos en la cuenta | `acceptCash` | Se muestra |
|---|---|---|
| QR, EFECTIVO, CARD | no | QR |
| QR, EFECTIVO, CARD | sí | QR, EFECTIVO |
| EFECTIVO, QR (ese orden) | sí | EFECTIVO, QR |
| TRANSFER, QR | — | QR |

Activar, desactivar o reordenar métodos en Nexus Payments se refleja sin
recompilar ni publicar nada. En demo, `demoMethods` simula esa configuración.

## Seguridad: la API key no va en el navegador

En una web, cualquiera ve con F12 lo que el navegador envía. Por eso
**`baseUrl` no apunta a Nexus con la API key real**. Apunta a una ruta del
propio servidor de la web (por ejemplo `/nexus/api`), que:

1. comprueba la sesión del usuario;
2. reenvía la petición a su backend, que es quien tiene la API key y crea el
   QR;
3. devuelve la respuesta con el mismo formato que Nexus.

Los boletos, o lo que se venda, los emite el **backend** después de confirmar
el pago con Nexus, nunca porque el navegador diga `PAID`.

## Qué no incluye

- **Pantallas.** Las dibuja cada web.
- **Tarjeta (POS Bancard).** Un navegador no puede llamar a un POS de la red
  local de forma segura.
- **Seguimiento del efectivo en pantalla.** Igual que en el tótem: se muestra
  el código y la venta queda pendiente; el cobro llega por el backend.

## Cómo está armado

| Archivo | Qué es |
|---|---|
| `web/main.dart` | Publica `window.NexusPayments` y traduce entre JavaScript y el SDK. |
| `lib/src/demo_adapter.dart` | El backend simulado del modo demo. |
| `nexus-payments.d.ts` | Tipos para TypeScript. |
| `tool/build.sh` | Compila a `dist/`. |

El módulo importa solo `package:payment_sdk_flutter/payment_sdk_core.dart`,
la entrada del SDK que no depende de Flutter. Si alguien agrega a esa entrada
algo que importe `package:flutter`, el módulo deja de compilar.
