// Emisor mínimo de avisos sísmicos (Cloudflare Worker, plan gratuito).
//
// Qué hace: cada minuto consulta /api/ultimos del ROA, detecta terremotos
// nuevos (o con la magnitud corregida) y publica un mensaje en los topics de
// Firebase. Nada más.
//
// Qué NO hace: no guarda ni sirve datos sísmicos. La app los pide al ROA
// directamente y los cachea en el móvil. Este Worker existe únicamente porque
// firmar los push requiere la clave de servicio, que no puede ir en el APK.
//
// Piezas: `scheduled` (cron), `fetch` (ciclo manual con ?clave=), `revisar`
// (descarga, compara y envía), `apuntarUltimo` (diagnóstico en KV, con tope de
// escrituras) y el bloque de Firebase (JWT RS256 + HTTP v1).
// Documentación completa: README.md de esta carpeta.

// Cloudflare no permite que un Worker pida una IP pelada (error 1003): hay que
// usar el nombre. alertes.roa.es resuelve a 150.214.94.17.
const URL_ROA = 'http://alertes.roa.es:20000/api/ultimos?dias=1';

// Niveles de suscripción: mg_mayor_1, mg_mayor_2, mg_mayor_3.
// Un móvil suscrito a mg_mayor_N quiere avisos de magnitud >= N.
const NIVELES = [1, 2, 3];

// Cambio de magnitud que merece un reaviso (RF-20), igual que en el backend.
const DELTA_APRECIABLE = 0.2;

// No se avisa de eventos más viejos que esto: si el Worker estuvo caído, no
// queremos que dispare una ráfaga de avisos atrasados. Se puede cambiar con la
// variable MINUTOS_MAXIMOS (útil para probar el envío con un evento ya visto).
const MINUTOS_MAXIMOS_POR_DEFECTO = 180;

// El plan gratuito de KV da 1.000 escrituras al día y el cron corre 1.440
// veces. Las pasadas rutinarias no deben escribir; el diagnóstico (`ultimo`)
// se limita a una escritura cada 15 minutos como mínimo. Con los avisos, que
// son raros y sí se anotan al momento, el peor caso queda en ~100/día.
const MINUTOS_ENTRE_DIAGNOSTICOS = 15;

export default {
  // Cron de Cloudflare: se ejecuta cada minuto.
  async scheduled(event, env, ctx) {
    const resultado = await revisar(env);
    console.log(JSON.stringify(resultado));
  },

  // Para probar a mano: /?clave=XXX  y  /?clave=XXX&enviar=false (modo seco)
  async fetch(request, env) {
    const url = new URL(request.url);
    if (!env.CLAVE_PRUEBA || url.searchParams.get('clave') !== env.CLAVE_PRUEBA) {
      return new Response('No autorizado', { status: 401 });
    }
    const enviar = url.searchParams.get('enviar') !== 'false';
    return Response.json(await revisar(env, enviar));
  },
};

/**
 * El estado guarda `id -> { mag, updated }`. Las versiones anteriores guardaban
 * solo la magnitud (un número); se aceptan al leer para que el primer despliegue
 * con el formato nuevo no reavise de golpe de todo el histórico.
 */
function leerAnterior(valor) {
  if (valor === undefined || valor === null) return null;
  if (typeof valor === 'number') return { mag: valor, updated: null };
  return valor;
}

/** Anota un evento en el estado con la forma nueva. */
function anotar(estado, evento) {
  estado.ids[evento.id] = { mag: evento.mag, updated: evento.updated ?? null };
}

async function revisar(env, enviar = true) {
  const respuesta = await fetch(URL_ROA, {
    cf: { cacheTtl: 0 },
    headers: {
      'User-Agent': 'SISMO-G5/1.0 (proyecto UCA; avisos sismicos)',
      Accept: 'application/json',
    },
  });
  if (!respuesta.ok) {
    // Se guarda el cuerpo del error: sin él es imposible saber si el ROA
    // bloquea por IP, por cabecera o porque está caído.
    const detalle = (await respuesta.text()).slice(0, 300);
    const fallo = { ok: false, error: `El ROA respondió ${respuesta.status}`, detalle };
    await apuntarUltimo(env, fallo);
    return fallo;
  }

  const datos = await respuesta.json();
  const eventos = Array.isArray(datos.eventos) ? datos.eventos : [];

  const estado = (await env.ESTADO.get('estado', 'json')) ?? {
    ids: {},
    arrancado: false,
  };
  const antes = JSON.stringify(estado);

  // Primera ejecución: se apunta el histórico sin avisar de nada.
  if (!estado.arrancado) {
    for (const e of eventos) anotar(estado, e);
    estado.arrancado = true;
    await env.ESTADO.put('estado', JSON.stringify(estado));
    const arranque = { ok: true, arranque: true, apuntados: eventos.length };
    await apuntarUltimo(env, arranque);
    return arranque;
  }

  const candidatos = eventos.filter((e) => {
    const anterior = leerAnterior(estado.ids[e.id]);
    if (!anterior) return true;                                   // nuevo
    if (Math.abs(e.mag - anterior.mag) < DELTA_APRECIABLE) return false;
    // RF-20: no basta con que la magnitud cambie; el ROA tiene que haber
    // vuelto a tocar el evento (`updated` más reciente) o no sabemos si es
    // una corrección de verdad. Misma regla que `logica._merece_reaviso`.
    if (!anterior.updated || !e.updated) return true;
    return Date.parse(e.updated) > Date.parse(anterior.updated);
  });

  const enviados = [];
  const descartados = [];
  const errores = [];
  const minutosMaximos = Number(env.MINUTOS_MAXIMOS ?? MINUTOS_MAXIMOS_POR_DEFECTO);

  for (const e of candidatos) {
    const edadMin = (Date.now() - Date.parse(e.time)) / 60000;
    if (edadMin > minutosMaximos) {
      descartados.push(e.id);
    } else if (enviar) {
      const resultado = await enviarAviso(env, e);
      if (resultado.ok) enviados.push(e.id);
      else errores.push({ id: e.id, motivo: resultado.motivo });
    }
    anotar(estado, e);
  }

  // Se olvidan los eventos que ya no vienen en la respuesta (más de un día).
  const vivos = {};
  for (const e of eventos) {
    vivos[e.id] = estado.ids[e.id] ?? { mag: e.mag, updated: e.updated ?? null };
  }
  estado.ids = vivos;

  // El plan gratuito de KV da 1000 escrituras al día y el cron corre cada
  // minuto: solo se escribe cuando el estado cambia de verdad. `antes` ya es
  // el JSON serializado; volver a pasarlo por JSON.stringify compara contra un
  // literal escapado y da distinto siempre (eso escribía cada minuto).
  const despues = JSON.stringify(estado);
  if (despues !== antes) {
    await env.ESTADO.put('estado', despues);
  }

  const resumen = { ok: true, candidatos: candidatos.length, enviados, descartados, errores };
  if (enviados.length || errores.length || descartados.length) {
    await apuntarUltimo(env, resumen);
  }
  return resumen;
}

/**
 * Deja en KV el resultado de la última pasada que hizo algo, para poder
 * diagnosticar sin `wrangler tail`. Si falla, no debe romper el aviso.
 *
 * Va limitado a propósito: un ROA caído hacía que cada pasada (una por minuto)
 * escribiera aquí, y 1.440 escrituras al día superan el cupo gratuito de KV
 * (1.000). Los avisos se anotan al momento; el resto, como mucho cada
 * MINUTOS_ENTRE_DIAGNOSTICOS.
 */
async function apuntarUltimo(env, resumen) {
  try {
    const ahora = Date.now();
    const urgente = (resumen.enviados?.length ?? 0) > 0;

    if (!urgente) {
      const previo = await env.ESTADO.get('ultimo', 'json');
      if (previo && ahora - (previo.cuandoMs ?? 0) < MINUTOS_ENTRE_DIAGNOSTICOS * 60000) {
        return;
      }
    }

    await env.ESTADO.put(
      'ultimo',
      JSON.stringify({ ...resumen, cuando: new Date(ahora).toISOString(), cuandoMs: ahora }),
    );
  } catch {
    /* el diagnóstico es lo de menos */
  }
}

// ---------------------------------------------------------------------------
// Firebase
// ---------------------------------------------------------------------------

let tokenEnCache = { valor: null, caduca: 0 };

async function tokenAcceso(env) {
  if (tokenEnCache.valor && Date.now() < tokenEnCache.caduca - 60000) {
    return tokenEnCache.valor;
  }

  const cuenta = JSON.parse(env.CUENTA_SERVICIO);
  const ahora = Math.floor(Date.now() / 1000);
  const cabecera = b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const cuerpo = b64url(
    JSON.stringify({
      iss: cuenta.client_email,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: 'https://oauth2.googleapis.com/token',
      iat: ahora,
      exp: ahora + 3600,
    }),
  );
  const firma = await firmar(`${cabecera}.${cuerpo}`, cuenta.private_key);

  const respuesta = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body:
      'grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer&assertion=' +
      `${cabecera}.${cuerpo}.${firma}`,
  });
  if (!respuesta.ok) {
    throw new Error(`Token: ${respuesta.status} ${await respuesta.text()}`);
  }

  const datos = await respuesta.json();
  tokenEnCache = {
    valor: datos.access_token,
    caduca: Date.now() + datos.expires_in * 1000,
  };
  return tokenEnCache.valor;
}

async function enviarAviso(env, evento) {
  const condicion = condicionTopics(evento.mag);
  if (!condicion) return { ok: false, motivo: 'magnitud por debajo de 1' };

  try {
    const token = await tokenAcceso(env);
    const proyecto = JSON.parse(env.CUENTA_SERVICIO).project_id;

    const mensaje = {
      message: {
        condition: condicion,
        notification: {
          title: 'Terremoto registrado',
          body: cuerpoAviso(evento),
        },
        data: {
          id: String(evento.id),
          mag: String(evento.mag),
          zona: String(evento.zona ?? evento.region ?? ''),
          lat: String(evento.lat),
          lon: String(evento.lon),
          time: String(evento.time),
        },
        android: { priority: 'high' },
      },
    };

    const respuesta = await fetch(
      `https://fcm.googleapis.com/v1/projects/${proyecto}/messages:send`,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify(mensaje),
      },
    );

    if (!respuesta.ok) {
      return { ok: false, motivo: `${respuesta.status} ${await respuesta.text()}` };
    }
    return { ok: true, id: (await respuesta.json()).name };
  } catch (error) {
    return { ok: false, motivo: String(error) };
  }
}

/** Título y cuerpo del aviso: factual, en pasado; la app no predice nada (RS-01). */
function cuerpoAviso(evento) {
  const lugar = evento.zona ?? evento.region ?? 'zona sin determinar';
  const fecha = new Date(evento.time);
  const dd = String(fecha.getUTCDate()).padStart(2, '0');
  const mm = String(fecha.getUTCMonth() + 1).padStart(2, '0');
  const hh = String(fecha.getUTCHours()).padStart(2, '0');
  const mi = String(fecha.getUTCMinutes()).padStart(2, '0');
  return `M${evento.mag} en ${lugar} · ${dd}/${mm} ${hh}:${mi} UTC`;
}

/** Avisa a los niveles <= magnitud del evento. M2.9 -> mg_mayor_1 || mg_mayor_2. */
function condicionTopics(mag) {
  const tope = Math.min(NIVELES[NIVELES.length - 1], Math.floor(mag));
  return NIVELES.filter((n) => n <= tope)
    .map((n) => `'mg_mayor_${n}' in topics`)
    .join(' || ');
}

// ---------------------------------------------------------------------------
// Utilidades de firma (WebCrypto, sin dependencias)
// ---------------------------------------------------------------------------

async function firmar(texto, clavePem) {
  const clave = await crypto.subtle.importKey(
    'pkcs8',
    pemABytes(clavePem),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const firma = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    clave,
    new TextEncoder().encode(texto),
  );
  return b64urlBytes(new Uint8Array(firma));
}

function pemABytes(pem) {
  const base64 = pem.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '');
  const binario = atob(base64);
  const bytes = new Uint8Array(binario.length);
  for (let i = 0; i < binario.length; i++) bytes[i] = binario.charCodeAt(i);
  return bytes.buffer;
}

function b64url(texto) {
  return b64urlBytes(new TextEncoder().encode(texto));
}

function b64urlBytes(bytes) {
  let binario = '';
  for (const b of bytes) binario += String.fromCharCode(b);
  return btoa(binario).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

export { revisar, condicionTopics, cuerpoAviso };
