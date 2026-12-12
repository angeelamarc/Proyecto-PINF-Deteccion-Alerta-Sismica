# Notificaciones: comprobaciones que cuestan horas

Notas de la primera prueba real de avisos, para no repetir el camino.
El funcionamiento del emisor (reglas, topics, despliegue y cupos) está en
[`../emisor/README.md`](../emisor/README.md).

## Cómo está montado

```
ROA ──(cron cada minuto)──► Worker de Cloudflare ──► FCM (topics) ──► móvil
```

- El **Worker** (`src/emisor/`) consulta el ROA, decide qué terremotos merecen
  aviso y firma el push con la clave de servicio de Firebase, que guarda como
  secreto. No depende de que haya un ordenador encendido.
- La **app** no envía nada: solo se suscribe a `mg_mayor_1`, `mg_mayor_2` o
  `mg_mayor_3` según el umbral de Ajustes.
- El backend de Python (`notificador.py`) hace lo mismo con la misma condición,
  para pruebas locales.

Estado del Worker, que es lo primero que hay que mirar si no llega nada. El
Worker solo contesta con la contraseña de prueba y **lanzando un ciclo a mano**:

```bash
# modo seco: consulta el ROA y dice qué haría, sin enviar
curl "https://sismo-emisor.sismo-g5.workers.dev/?clave=$CLAVE&enviar=false"
# {"ok":true,"candidatos":1,"enviados":[],"descartados":[…],"errores":[]}
```

El resultado de cada ciclo del cron queda en KV, en la clave `ultimo`, y se lee
con la API de Cloudflare (no hay endpoint público para eso):

```bash
curl -s -H "Authorization: Bearer $CF_TOKEN" \
  "https://api.cloudflare.com/client/v4/accounts/$A/storage/kv/namespaces/$NS/values/ultimo" | jq .
```

Ojo: KV sirve caché de lectura hasta 60 s, así que un valor viejo justo después
de un envío no significa que no se haya enviado.

## 1. En primer plano no se muestra nada

Si la app está abierta, FCM entrega el mensaje a la app y **no lo pinta en la
bandeja**. Solo entra en `onMessage`, que ahora mismo únicamente escribe en el
log. No es un fallo: es cómo funciona Android.

Para probar un aviso de verdad: **pulsa Home** y dispara el push después.

## 2. MIUI bloquea los push de fondo

En un Xiaomi/Redmi hay que hacer dos cosas o las notificaciones no llegan
nunca, aunque el móvil esté suscrito y la app funcione:

- Ajustes → Apps → SISMO → **Ahorro de batería → Sin restricciones**
- Ajustes → Apps → SISMO → **Autoarranque activado**

Esto fue lo que impedía que llegara el aviso en la primera prueba.

## 3. El umbral de magnitud filtra de verdad

`mg_mayor_N` significa "avisadme de magnitud ≥ N". Un M2.9 **no** se envía a
quien esté suscrito a `mg_mayor_3`. Si pruebas con un sismo pequeño, baja el
umbral en Ajustes o dispara a los tres niveles.

## 4. El backend y el Worker deben mandar la misma condición

La app solo se suscribe a topics de magnitud. Si el emisor usa condiciones que
exigen además un topic de zona (`'zona_i_j' in topics`), **ningún móvil las
cumple y el aviso se pierde en silencio**: FCM responde 200 igualmente.

## Cómo comprobar la suscripción del móvil

Ajustes → Avisos. Bajo el interruptor pone el estado:

- `Suscrito: mg_mayor_1` → correcto
- `Suscrito: ninguno` → no hay topic activo
- `error: ...` / `permiso denied` → Firebase no arrancó o falta el permiso

Ojo: ese texto muestra el permiso solo cuando Firebase **no** está listo. Si
dice "Suscrito", la suscripción es correcta pero no informa del permiso.
