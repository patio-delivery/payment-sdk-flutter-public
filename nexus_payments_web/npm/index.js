// Ejecuta el SDK compilado (publica globalThis.NexusPayments) y lo exporta.
// Solo en el navegador: importarlo con import() dentro de código de cliente.
import "./nexus-payments.js";
export const NexusPayments = globalThis.NexusPayments;
