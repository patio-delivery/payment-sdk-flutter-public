// Tipos de `window.NexusPayments` (módulo web del SDK de Nexus Payments).
// Copia este archivo junto a nexus-payments.js en el proyecto web.

export type NexusPaymentStatus =
  | "PENDING"
  | "PAID"
  | "ERROR"
  | "EXPIRED"
  | "CANCELLED"
  | "UNKNOWN";

export interface NexusCreateOptions {
  /** URL absoluta del backend, con `/api`. En la web debe ser una ruta propia
   *  (p. ej. `${location.origin}/nexus/api`) que no exponga la API key. */
  baseUrl?: string;
  /** Credencial que el SDK manda como `Authorization: Bearer`. */
  apiKey?: string;
  /** Backend simulado: no llama a nada real. */
  demo?: boolean;
  /** En demo: milisegundos hasta que el pago figura PAID (8000 por defecto). */
  demoPaidAfterMs?: number;
  /** Escribe cada petición en la consola. */
  logging?: boolean;
  /** Tiempo máximo de cada petición (30000 por defecto). */
  timeoutMs?: number;
  /** Ofrecer EFECTIVO si la cuenta lo tiene activo (como `onCashPayment` en
   *  el tótem). Por defecto no. La tarjeta nunca se ofrece en la web. */
  acceptCash?: boolean;
  /** En demo: los métodos "activos en la base de datos" (QR, EFECTIVO y CARD
   *  por defecto). Sirve para probar qué muestra cada configuración. */
  demoMethods?: string[];
}

/** Un método que se puede ofrecer, en el orden que define el backend. */
export interface NexusPaymentMethod {
  /** "QR" | "EFECTIVO" (el SDK oculta los que no sabe cobrar). */
  code: string;
  name: string;
  description: string | null;
  iconUrl: string | null;
  currency: string | null;
  position: number;
  isQr: boolean;
  isCash: boolean;
}

export interface NexusCashRequest {
  orderId: string;
  amount: number;
  description?: string;
}

/** Pago en efectivo: el cliente lleva `code` a caja. Queda PENDING hasta que
 *  caja lo cobra o lo cancela; no vence solo. */
export interface NexusCashPayment {
  code: string;
  orderId: string;
  amount: number;
  status: NexusPaymentStatus;
  currency: string | null;
  description: string | null;
  createdAt: string | null;
}

export interface NexusQrRequest {
  /** Referencia única del pago. */
  orderId: string;
  amount: number;
  description?: string;
  /** Cuánto vale el QR en el proveedor, en ms. Sin él vale 24 h: conviene
   *  pasarlo igual al tiempo que muestra la pantalla. */
  expiresInMs?: number;
}

export interface NexusQr {
  paymentId: string;
  status: NexusPaymentStatus;
  qrImageBase64: string;
  /** Lista para `<img src>`; null si el backend no mandó imagen. */
  qrDataUrl: string | null;
  dueDate: string | null;
}

export interface NexusError {
  name:
    | "NetworkException"
    | "RequestTimeoutException"
    | "AuthenticationException"
    | "ValidationException"
    | "PaymentNotFoundException"
    | "ProviderException"
    | "RateLimitException"
    | "BackendException"
    | "StatusWatchTimeoutException"
    | "CardTerminalException"
    | "ConfigError"
    | "UnexpectedError";
  message: string;
  statusCode?: number | null;
  /** Si tiene sentido volver a intentar. */
  retryable: boolean;
}

export interface NexusWatchHandlers {
  /** Cada cambio de estado. Termina solo en PAID, ERROR, EXPIRED o CANCELLED. */
  onStatus?: (status: NexusPaymentStatus) => void;
  /** Errores; los `retryable` no cortan el seguimiento. */
  onError?: (error: NexusError) => void;
  /** El seguimiento terminó (estado final, error no reintentable o tiempo agotado). */
  onDone?: () => void;
}

export interface NexusWatchOptions {
  /** Cada cuánto consulta (3000 por defecto). */
  intervalMs?: number;
  /** Tiempo máximo de seguimiento (15 min por defecto). */
  timeoutMs?: number;
}

export interface NexusClient {
  /** Los métodos a mostrar, con la misma regla que el tótem: los activos en
   *  el backend que el SDK sabe cobrar; EFECTIVO solo con `acceptCash`;
   *  nunca CARD. Activar o desactivar uno en la base de datos se refleja
   *  aquí sin recompilar. */
  getPaymentMethods(): Promise<NexusPaymentMethod[]>;
  /** Crea el pago en efectivo y su código (requiere `acceptCash`). Repetirlo
   *  con la misma orden pendiente devuelve el mismo código. */
  createCashPayment(request: NexusCashRequest): Promise<NexusCashPayment>;
  /** Estado del pago en efectivo de `orderId`. */
  getCashStatus(orderId: string): Promise<NexusPaymentStatus>;
  /** Crea el pago y su QR. Rechaza con `NexusError`. */
  generateQr(request: NexusQrRequest): Promise<NexusQr>;
  /** Estado actual del pago de `orderId`. */
  getStatus(orderId: string): Promise<NexusPaymentStatus>;
  /** Consulta el estado periódicamente. Devuelve la función para dejar de escuchar. */
  watchStatus(orderId: string, handlers: NexusWatchHandlers, options?: NexusWatchOptions): () => void;
  /** Cierra las conexiones; el cliente ya no se puede usar. */
  dispose(): void;
}

export interface NexusPaymentsApi {
  version: string;
  /** No lanza: con una configuración inválida (p. ej. `baseUrl` no absoluta)
   *  devuelve un cliente cuyas llamadas rechazan con `ConfigError`. */
  create(options: NexusCreateOptions): NexusClient;
}

declare global {
  interface Window {
    NexusPayments?: NexusPaymentsApi;
  }
}
