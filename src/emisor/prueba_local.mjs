// Prueba local del emisor: simula el ROA, el token de Google y FCM.
// Verifica la lógica de avisos (nuevos, RF-20) y que el mensaje salga bien
// formado, sin tocar Firebase de verdad.
//
//   node prueba_local.mjs

import { readFileSync } from 'node:fs';
import { generateKeyPairSync } from 'node:crypto';
import { revisar, condicionTopics, cuerpoAviso } from './src/index.js';

// Firma de mentira: si hay una clave en CLAVE_PRUEBA_PEM (o en /tmp) se usa;
// si no, se genera una desechable en memoria. Así la prueba no depende de tener
// nada preparado.
function claveDePrueba() {
  const ruta = process.env.CLAVE_PRUEBA_PEM ?? '/tmp/clave_prueba.pem';
  try {
    return readFileSync(ruta, 'utf8');
  } catch {
    return generateKeyPairSync('rsa', {
      modulusLength: 2048,
      privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
      publicKeyEncoding: { type: 'spki', format: 'pem' },
    }).privateKey;
  }
}

const clave = claveDePrueba();

const almacen = new Map();
const env = {
  ESTADO: {
    async get(k, tipo) {
      const v = almacen.get(k);
      if (v === undefined) return null;
      return tipo === 'json' ? JSON.parse(v) : v;
    },
    async put(k, v) {
      almacen.set(k, v);
    },
  },
  CUENTA_SERVICIO: JSON.stringify({
    client_email: 'prueba@sismo-roa.iam.gserviceaccount.com',
    project_id: 'sismo-roa',
    private_key: clave,
  }),
  CLAVE_PRUEBA: 'secreta',
};

// --- estado del ROA simulado ------------------------------------------------
const haceMinutos = (m) => new Date(Date.now() - m * 60000).toISOString();
let eventosRoa = [
  { id: 'roa2026a', time: haceMinutos(30), lat: 36.5, lon: -7.6, depth: 10, mag: 2.2, mag_type: 'M', zona: 'Golfo de Cádiz', region: 'Gulf of Cadiz', revisado: false, updated: haceMinutos(25) },
  { id: 'roa2026b', time: haceMinutos(90), lat: 37.1, lon: -4.2, depth: 5, mag: 1.4, mag_type: 'M', zona: 'Andalucía oriental', region: 'Andalucia', revisado: true, updated: haceMinutos(80) },
];

const enviados = [];
globalThis.fetch = async (url, opciones = {}) => {
  const u = String(url);

  if (u.includes('alertes.roa.es')) {
    return Response.json({ generated: new Date().toISOString(), stale: false, n: eventosRoa.length, eventos: eventosRoa });
  }
  if (u.includes('oauth2.googleapis.com')) {
    return Response.json({ access_token: 'token_falso', expires_in: 3600 });
  }
  if (u.includes('fcm.googleapis.com')) {
    enviados.push(JSON.parse(opciones.body));
    return Response.json({ name: 'projects/sismo-roa/messages/1' });
  }
  throw new Error(`fetch inesperado: ${u}`);
};

const comprobar = (nombre, condicion) => {
  console.log(`${condicion ? 'OK  ' : 'FALLO'} ${nombre}`);
  if (!condicion) process.exitCode = 1;
};

// 1. Primera ejecución: apunta el histórico, no avisa de nada.
let r = await revisar(env);
comprobar('arranque en frío no avisa', r.arranque === true && enviados.length === 0);

// 2. Terremoto nuevo -> un aviso.
eventosRoa = [
  ...eventosRoa,
  { id: 'roa2026c', time: haceMinutos(2), lat: 36.09, lon: -3.72, depth: 0, mag: 1.2, mag_type: 'M', zona: 'Mar de Alborán', region: 'Alboran Sea', revisado: false, updated: haceMinutos(1) },
];
r = await revisar(env);
comprobar('detecta el nuevo y envía uno', r.enviados.length === 1 && enviados.length === 1);
comprobar('el cuerpo es factual', enviados[0].message.notification.title === 'Terremoto registrado');
comprobar('lleva los datos del evento', enviados[0].message.data.id === 'roa2026c');
comprobar('M1.2 solo avisa a nivel 1', enviados[0].message.condition === "'mg_mayor_1' in topics");

// 3. Misma descarga -> no repite.
r = await revisar(env);
comprobar('no repite el aviso', r.enviados.length === 0 && enviados.length === 1);

// 4. Magnitud corregida en +0.3 -> reavisa (RF-20).
eventosRoa = eventosRoa.map((e) => (e.id === 'roa2026c' ? { ...e, mag: 1.5, updated: haceMinutos(0) } : e));
r = await revisar(env);
comprobar('reavisa al corregir +0.3', r.enviados.length === 1 && enviados.length === 2);

// 5. Corrección pequeña (+0.1) -> no reavisa.
eventosRoa = eventosRoa.map((e) => (e.id === 'roa2026c' ? { ...e, mag: 1.6 } : e));
r = await revisar(env);
comprobar('no reavisa por +0.1', r.enviados.length === 0 && enviados.length === 2);

// 6. Cambia la magnitud, pero el ROA no ha vuelto a tocar el evento -> no reavisa.
eventosRoa = eventosRoa.map((e) => (e.id === 'roa2026c' ? { ...e, mag: 2.4 } : e));
r = await revisar(env);
comprobar('no reavisa si el ROA no revisó el evento', r.enviados.length === 0 && enviados.length === 2);

// 7. La misma corrección con `updated` más reciente -> sí reavisa (RF-20).
const updatedNuevo = new Date(Date.parse(eventosRoa.find((e) => e.id === 'roa2026c').updated) + 3_600_000).toISOString();
eventosRoa = eventosRoa.map((e) => (e.id === 'roa2026c' ? { ...e, updated: updatedNuevo } : e));
r = await revisar(env);
comprobar('reavisa si la corrección es posterior', r.enviados.length === 1 && enviados.length === 3);

// 8. Evento viejo que aparece de golpe -> no avisa (evita ráfagas atrasadas).
eventosRoa = [...eventosRoa, { id: 'roa2026viejo', time: haceMinutos(600), lat: 36, lon: -6, depth: 0, mag: 3.1, mag_type: 'M', zona: 'Cádiz', region: 'Cadiz', revisado: true, updated: haceMinutos(590) }];
r = await revisar(env);
comprobar('no avisa de un evento de hace 10 h', r.enviados.length === 0 && r.descartados.includes('roa2026viejo'));

// 9. Condiciones por magnitud.
comprobar('M0.4 no avisa a nadie', condicionTopics(0.4) === '');
comprobar('M2.9 avisa a niveles 1 y 2', condicionTopics(2.9) === "'mg_mayor_1' in topics || 'mg_mayor_2' in topics");
comprobar('M4.2 avisa a los tres', condicionTopics(4.2) === "'mg_mayor_1' in topics || 'mg_mayor_2' in topics || 'mg_mayor_3' in topics");

// 10. Cuerpo del aviso.
const texto = cuerpoAviso({ mag: 2.9, zona: 'Golfo de Cádiz', time: '2026-12-02T15:04:25.796Z' });
comprobar('cuerpo con hora UTC', texto === 'M2.9 en Golfo de Cádiz · 02/12 15:04 UTC');

// 11. Estado con el formato antiguo (id -> magnitud): no rompe ni reavisa de golpe.
const almacenAntiguo = new Map([
  ['estado', JSON.stringify({ ids: { roa2026a: 2.2, roa2026b: 1.4, roa2026c: 2.4 }, arrancado: true })],
]);
const envAntiguo = {
  ...env,
  ESTADO: {
    async get(k, tipo) {
      const v = almacenAntiguo.get(k);
      if (v === undefined) return null;
      return tipo === 'json' ? JSON.parse(v) : v;
    },
    async put(k, v) {
      almacenAntiguo.set(k, v);
    },
  },
};
const antesDelViejo = enviados.length;
r = await revisar(envAntiguo);
comprobar('acepta el estado con formato antiguo',
  r.ok === true && r.enviados.length === 0 && enviados.length === antesDelViejo);

console.log(`\nAvisos emitidos en total: ${enviados.length}`);
