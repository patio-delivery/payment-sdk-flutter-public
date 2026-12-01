# SDK en la web · nexus_payments_web

Cómo se usa el SDK de Nexus Payments en una web (React, Next.js…). Para el
SDK en Flutter, lee el [README](../README.md) y la
[guía de integración](INTEGRACION.md).

## Contenido

1. [Qué es](#1-qué-es)
2. [Cómo funciona](#2-cómo-funciona)
3. [Por qué así](#3-por-qué-así)
4. [Límites](#4-límites)
5. [Usarlo en tu web](#5-usarlo-en-tu-web)
6. [Versiones](#6-versiones)

---

## 1. Qué es

La **lógica** del SDK (pedir el QR, seguir el estado, métodos, errores,
tiempos) compilada a **un archivo JavaScript**, sin Flutter ni pantallas. Tu
web dibuja con su propia tecnología; el SDK hace el trabajo.

```text
payment_sdk_flutter (un solo SDK)
 ├── pantallas Flutter          → apps Flutter
 └── lógica (payment_sdk_core)  → nexus_payments_web → nexus-payments.js (~280 KB) → webs
```

| Pieza | Dónde |
|---|---|
| Módulo web (entrada JS, demo, tipos, build) | [`nexus_payments_web/`](../nexus_payments_web/) |
| Lógica sin Flutter | [`lib/payment_sdk_core.dart`](../lib/payment_sdk_core.dart) |
| Publicación automática | [`.github/workflows/release.yml`](../.github/workflows/release.yml) |

---

## 2. Cómo funciona

```text
 NAVEGADOR                       SERVIDOR DE TU WEB                    NEXUS PAYMENTS
┌───────────────────────┐      ┌──────────────────────────────┐      ┌────────────────┐
│ Tu web dibuja         │      │ /nexus/api/*                  │      │ POST /qr       │
│   ▲                   │      │  1. exige sesión              │      │ GET /qr/status │
│ nexus-payments.js ────┼────► │  2. solo rutas permitidas     │────► │ GET /payment-  │
│ (el SDK)              │      │  3. pone la API key           │      │     methods    │
└───────────────────────┘      └──────────────────────────────┘      └────────────────┘
        la API key nunca llega aquí
```

1. Tu web carga `nexus-payments.js` y crea un cliente con `baseUrl` apuntando
   a **su propio servidor**, no a Nexus Payments.
2. `getPaymentMethods()` trae los métodos activos de la cuenta (con la misma
   regla que las pantallas Flutter) y la web los muestra.
3. `generateQr()` crea el QR; `watchStatus()` consulta cada 3 s hasta
   `PAID`, `EXPIRED` o `ERROR`.
4. Con `PAID`, tu web registra la venta. Es el flujo **V2** del SDK, dibujado
   por tu web.

---

## 3. Por qué así

| Decisión | Motivo |
|---|---|
| **Tu web dibuja, no Flutter** | Flutter Web pesa ~9 MB, va en un iframe y no se ve como tu web. El `.js` pesa ~280 KB y tu web usa sus propios componentes. |
| **Un solo SDK compilado** | La misma lógica que las apps Flutter: una corrección llega a las dos a la vez. |
| **La API key queda en el servidor** | En el navegador cualquiera la ve con F12 y podría cobrar a nombre del comercio. |
| **Siempre la última versión** | Cada versión publica un release "latest"; tu web puede cargar siempre esa o fijar una. |

---

## 4. Límites

- **Tarjeta (POS Bancard):** un navegador no puede llamar a un POS de la red
  local (mixed content, CORS, red privada) y un error de CORS se vería como
  "no llegó", con riesgo de cobrar dos veces. `getPaymentMethods` nunca
  devuelve `CARD` en la web.
- **Efectivo:** es un código para pagar en caja. Solo aparece si tu web lo
  activa (`acceptCash: true`).
- **Cargar el `.js` directo desde GitHub:** GitHub no lo sirve como script
  para el navegador; el servidor de tu web lo descarga y lo entrega.

---

## 5. Usarlo en tu web

**1. Cargar el SDK.** Con npm (recomendado; cómo instalarlo en 6):

```ts
const { NexusPayments } = await import("@patio-delivery/nexus-payments"); // solo en el navegador
```

O con un `<script>` (una vez por página), y después usas `window.NexusPayments`:

```ts
const script = document.createElement("script");
script.src = "/sdk/nexus-payments.js";     // ruta de tu propio servidor (ver 6)
document.head.append(script);
```

**2. Crear el cliente y cobrar:**

```ts
const nexus = NexusPayments.create({
  baseUrl: `${location.origin}/nexus/api`, // tu servidor
  apiKey: "session",                       // la real la pone tu servidor
});

const metodos = await nexus.getPaymentMethods();         // [{ code: "QR", name: "Pago QR" }]
const qr = await nexus.generateQr({ orderId, amount: 150, description: "Entradas" });
// <img src={qr.qrDataUrl} />

const stop = nexus.watchStatus(orderId, {
  onStatus: (s) => s === "PAID" && registrarVenta(),
  onError: (e) => !e.retryable && mostrarError(e.message),
});
// al cerrar la pantalla: stop(); nexus.dispose();
```

**3. La ruta de tu servidor** (obligatoria): reenvía a Nexus Payments con la
API key, exige sesión y deja pasar solo `payment-methods`, `qr`,
`qr/status/:order`, `cash` y `cash/status/:order`. Devuelve al navegador solo
lo que la pantalla necesita.

**Confirma el pago desde tu servidor** antes de entregar lo vendido: no
confíes solo en que el navegador diga `PAID`.

**Modo demo:** `create({ demo: true })` usa un backend simulado dentro del
SDK (el QR figura `PAID` a los 8 s). Sirve para armar la pantalla sin Nexus
Payments.

Funciones, opciones y errores: [`nexus_payments_web/README.md`](../nexus_payments_web/README.md)
y los tipos en `nexus-payments.d.ts`.

---

## 6. Versiones

Cada versión del SDK (`v0.X.Y`) publica un GitHub Release con
`nexus-payments.js`, `nexus-payments.d.ts` y el paquete npm
`patio-delivery-nexus-payments-0.X.Y.tgz`. La última siempre está en:

```text
https://github.com/patio-delivery/payment-sdk-flutter-public/releases/latest/download/nexus-payments.js
```

| Situación | Qué hacer |
|---|---|
| Instalar con npm (versión fija, con tipos) | `npm install https://github.com/patio-delivery/payment-sdk-flutter-public/releases/download/v0.X.Y/patio-delivery-nexus-payments-0.X.Y.tgz` |
| Usar siempre la última | Tu servidor descarga `releases/latest/download/nexus-payments.js` y lo sirve (por ejemplo en `/sdk/nexus-payments.js`) |
| Fijar una versión sin npm | Descarga `releases/download/v0.X.Y/nexus-payments.js` |
| Cambió la API del SDK | Con npm, instala la versión nueva; sin npm, copia el nuevo `nexus-payments.d.ts` a tu web |
| Compilarlo tú | `nexus_payments_web/tool/build.sh` → `nexus_payments_web/dist/` y `nexus_payments_web/npm/*.tgz` |

`NexusPayments.version` dice qué versión está corriendo.
