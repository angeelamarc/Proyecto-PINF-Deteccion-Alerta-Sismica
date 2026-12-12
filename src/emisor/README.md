# Emisor de avisos (Cloudflare Worker)

Documento de referencia del servicio que manda las **notificaciones** de la
aplicación. Cubre qué hace, con qué reglas decide, cómo se despliega y cómo se
diagnostica cuando algo no llega.

```
ROA (/api/ultimos) ──cron cada minuto──► Worker ──HTTP v1──► FCM (topics) ──► móvil
```

## 1. Qué es y qué no es

- **Es** el único componente que puede enviar un aviso: consulta el ROA, decide
  si hay algo nuevo y firma el push con la clave de servicio de Firebase.
- **No** sirve datos sísmicos: la app descarga los terremotos directamente del
  ROA y los guarda en el móvil.
- **No** es una alerta temprana (RS-01): los avisos hablan siempre de
  terremotos **ya registrados**, en pasado, y no predicen nada.

## 2. Por qué vive en Cloudflare

Firmar un push de Firebase exige la clave de servicio del proyecto, y esa clave
permite mandar avisos a **todos** los móviles. No puede ir dentro del APK
(cualquiera la extraería y podría enviar un aviso falso). El Worker la guarda
como **secreto** de Cloudflare y se ejecuta cada minuto sin depender de que
haya un ordenador encendido (RD-05).

## 3. Cuándo se avisa

Cada pasada (una por minuto) descarga
`GET http://alertes.roa.es:20000/api/ultimos?dias=1` y compara con el estado
guardado en KV (`id → { magnitud, updated }`):

| Situación | ¿Avisa? |
|---|---|
| ID que no está en el estado | **Sí** (terremoto nuevo, RF-16) |
| Ya visto, `updated` más reciente y \|Δmagnitud\| ≥ 0,2 | **Sí** (reaviso, RF-20) |
| Ya visto, `updated` más reciente y \|Δmagnitud\| < 0,2 | No |
| Ya visto y `updated` igual (misma descarga) | No |
| Ya visto con magnitud distinta pero `updated` sin avanzar | No |
| Evento nuevo con más de 180 min de antigüedad | No (se apunta y se descarta) |

Notas:

- El umbral de 0,2 (`DELTA_APRECIABLE`) y la exigencia de `updated` más reciente
  son **la misma regla** que `logica._merece_reaviso` del backend. El ROA
  confirma en la descripción de sus campos que `updated` cambia cuando el
  terremoto «se ha revisado o corregido».
- Los eventos de más de 3 horas se ignoran para no disparar una ráfaga de
  avisos atrasados si el Worker estuvo caído. Se puede ajustar con la variable
  `MINUTOS_MAXIMOS`.
- La **primera** ejecución (KV vacío) solo apunta el histórico: no avisa de los
  terremotos que ya había.
- El aviso lleva magnitud, zona y hora en el texto, y en `data` el `id`, la
  magnitud, la zona, las coordenadas y el instante, para que al pulsarlo se abra
  la ficha (RF-19).

## 4. Topics y suscripción

Los avisos se publican por **condición** sobre topics de magnitud, no a
dispositivos concretos:

```
mg_mayor_1   M ≥ 1
mg_mayor_2   M ≥ 2
mg_mayor_3   M ≥ 3
```

Un terremoto de M2.9 publica a `'mg_mayor_1' in topics || 'mg_mayor_2' in topics`.
La app se suscribe en `lib/resources/notifications/` al topic que corresponde al
umbral elegido en Ajustes y se da de baja de los que sobran; el usuario puede
apagar los avisos o ponerlos en silencio (RF-18).

> La zona de los avisos (RF-17) **no** está implementada: haría falta la rejilla
> de celdas y la posición del usuario. Está anotado como pendiente en el README
> principal.

## 5. Piezas del Worker

| Pieza | Dónde | Para qué |
|---|---|---|
| `scheduled()` | `src/index.js` | Entrada del cron; ejecuta `revisar()`. |
| `fetch()` | `src/index.js` | Solo para pruebas manuales; exige `?clave=CLAVE_PRUEBA`. |
| `revisar()` | `src/index.js` | Descarga, compara, envía y anota. |
| KV `estado` | namespace `ESTADO` | `{ ids: { id: {mag, updated} }, arrancado }`. |
| KV `ultimo` | namespace `ESTADO` | Diagnóstico: último resultado que hizo algo. |
| `CUENTA_SERVICIO` | secreto | JSON completo de la cuenta de servicio de Firebase. |
| `CLAVE_PRUEBA` | secreto | Contraseña para lanzar un ciclo a mano. |

El estado se lee con `get(..., 'json')`; si viene del formato antiguo
(`id → magnitud`, un número) se acepta, para que un despliegue no reavise de
todo el histórico.

## 6. Puesta en marcha (una vez)

```bash
cd src/emisor
npx wrangler login                                   # abre el navegador
npx wrangler kv namespace create ESTADO              # copia el id que imprime
# pega ese id en wrangler.toml, en [[kv_namespaces]] -> id

npx wrangler secret put CUENTA_SERVICIO              # pega el JSON entero
npx wrangler secret put CLAVE_PRUEBA                 # contraseña para pruebas

npx wrangler deploy
```

Requisitos: cuenta de Cloudflare (el plan gratuito basta) y el proyecto de
Firebase dado de alta (`docs/alta_firebase.md`).

## 7. Desplegar cambios y comprobar

```bash
npx wrangler deploy          # imprime la versión y la URL
npx wrangler tail            # logs en vivo (WebSocket; falla tras algunos proxies)
```

Estado actual: `https://sismo-emisor.sismo-g5.workers.dev`, cron `* * * * *`.

Comprobaciones, de menos a más:

```bash
# 1) Ciclo en seco: consulta el ROA y dice qué haría, sin enviar nada.
curl "https://sismo-emisor.sismo-g5.workers.dev/?clave=$CLAVE&enviar=false"
# {"ok":true,"candidatos":0,"enviados":[],"descartados":[],"errores":[]}

# 2) Último resultado guardado (no hay endpoint público: se lee de KV).
curl -s -H "Authorization: Bearer $TOKEN" \
  "https://api.cloudflare.com/client/v4/accounts/$CUENTA/storage/kv/namespaces/$NS/values/ultimo" | jq .

# 3) Consumo de KV por día (para vigilar el cupo).
#    GraphQL: kvOperationsAdaptiveGroups { dimensions { actionType date } count }
```

Ojo: KV cachea las lecturas hasta 60 s, así que un valor viejo justo después de
un envío no significa que el aviso no haya salido.

## 8. Límites del plan gratuito

| Recurso | Cupo | Consumo real |
|---|---|---|
| Peticiones | 100.000/día | ~1.440 (una por minuto) |
| Cron | 5 disparadores/cuenta, mínimo 1 min | 1 |
| KV lecturas | 100.000/día | ~1.440 + las de `ultimo` |
| KV escrituras | **1.000/día** | **14** en un día normal, **96** con el ROA caído 24 h |
| CPU | 10 ms por invocación | muy por debajo |

Las escrituras son el recurso justo, así que el código evita escribir cuando no
cambia nada: `estado` solo se escribe si el JSON cambia, y `ultimo` como mucho
cada 15 minutos (salvo que se envíe un aviso, que se anota al momento).

> El cupo se superó una vez porque `antes` (ya un string) se comparaba con
> `JSON.stringify(antes)`: daba distinto siempre y escribía `estado` en cada
> pasada (1.440/día). Si vuelve a aparecer el aviso de Cloudflare, lo primero es
> mirar las escrituras KV por día.

## 9. Problemas típicos

| Síntoma | Qué mirar |
|---|---|
| No llega ningún aviso | `curl` en seco: ¿`candidatos` > 0? ¿`errores`? Comprobar que el móvil está suscrito al topic de su umbral. |
| Llega el mismo aviso dos veces | Que no haya dos Workers o dos crons leyendo el mismo namespace; el estado se perdería entre ellos. |
| Avisos de eventos viejos | `MINUTOS_MAXIMOS` demasiado alto o KV borrado (vuelve a arrancar en frío). |
| `el ROA respondió 503` | El servicio está caído o *stale* (RD-06); se reintenta cada minuto y `ultimo` guarda el detalle. |
| Error 1003 al consultar el ROA | Se está usando la IP pelada; Cloudflare exige el nombre (`alertes.roa.es`). |
| Cloudflare avisa de cupo | Escrituras KV/día (ver §8) o, si se cambió el cron, peticiones. |
| `invalid_grant` al firmar | Secreto `CUENTA_SERVICIO` incompleto (comillas o saltos de línea del JSON). |

## 10. Pruebas locales

No hace falta cuenta ni desplegar nada:

```bash
node prueba_local.mjs    # lógica: nuevos, RF-20, eventos viejos, topics
node simula_cuota.mjs    # un día de cron y cuenta las escrituras en KV
```

`prueba_local.mjs` simula el ROA, el token de Google y FCM (no toca Firebase) y
cubre 16 comprobaciones, incluidas las del formato antiguo del estado. Genera
una clave RSA desechable en memoria si no encuentra `CLAVE_PRUEBA_PEM`, así que
no hay que preparar nada.
`simula_cuota.mjs` recorre 1.440 pasadas con el ROA normal y con el ROA caído, y
sale con error si se pasa de las 1.000 escrituras diarias.

## 11. Seguridad

- La clave de servicio **solo** vive como secreto de Cloudflare; nunca en el
  repo (RNF-16). Si se filtra, hay que revocarla en Firebase y volver a subirla.
- `CLAVE_PRUEBA` protege el endpoint manual; sin ella, `fetch()` devuelve 401.
- El Worker habla con el ROA por **HTTP** porque el ROA no ofrece TLS en ningún
  puerto, y con Google/FCM por HTTPS. Es una limitación del origen, anotada como
  riesgo para RNF-15.
- La app no guarda ni envía datos personales (RNF-13/RNF-14): solo se suscribe a
  un topic.
