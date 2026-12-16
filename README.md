# Aplicación móvil de información sísmica del ROA

*(nombre corto propuesto: **SISMO** — Sistema de Información Sísmica y Monitorización
Operativa; pendiente de confirmar con el cliente)*

Aplicación móvil que muestra los terremotos registrados por la red sísmica del **Real
Observatorio de la Armada (ROA)** — Sección de Geofísica, San Fernando (Cádiz) — y avisa
al usuario cuando se publica uno nuevo, **aunque la aplicación esté cerrada**.

Proyecto de **Proyectos Informáticos de Ingeniería — PINF 2026**. Equipo **G5**.

---

## Qué es y qué no es

- **Es** una aplicación **informativa**: muestra los terremotos **ya ocurridos** y avisa
  cuando aparece uno nuevo. Referencia de partida: la app de terremotos del IGN. Los avisos
  los publica un Worker de Cloudflare; su funcionamiento está en `src/emisor/README.md`.
- **NO es** un sistema de **alerta temprana**: no puede dar a entender que avisa antes de
  que llegue la sacudida (**RS-01**).

> **Aviso legal** (primera apertura y apartado sobre el ROA, **RS-02**): los datos son
> informativos, pueden ser provisionales y cambiar tras revisarlos, y **no sustituyen** a
> las indicaciones de Protección Civil ni del 112.

## Datos del proyecto

| | |
|---|---|
| **Nombre del proyecto** | Aplicación móvil de información sísmica del ROA |
| **Nombre corto** | Pendiente de acordar con el cliente (propuesta: SISMO) |
| **Cliente** | Real Observatorio de la Armada, Sección de Geofísica (San Fernando, Cádiz) |
| **Contacto del cliente** | David Rodríguez Collantes, Teniente de Navío |
| **Equipo** | Grupo G5, 13 integrantes |
| **Jefe de proyecto** | Francisco Javier Sánchez González |
| **Repositorio** | `github.com/jaimediez9/Proyecto-PINF-Deteccion-Alerta-Sismica` |
| **Inicio del proyecto** | 23/09/2026 |
| **Fecha del pliego** | 30/10/2026 |
| **Entrega final** | Pendiente de acordar con el cliente |

## Equipo y roles (13 personas)

- **Jefe de proyecto (1):** Francisco Javier Sánchez González.
- **Analistas (2):** Hugo Freire del Río, Adrián Bernal Moreno — requisitos, modelado,
  consultas al cliente, planificación y documentación.
- **Diseñadores (3):** Eduardo Carrasco Ahumada, Daniel Rodríguez Sánchez, Emilio Díaz
  Carmona — maquetas, diseño de clases y de la base de datos.
- **Programadores (5):** Jaime Díez Pica, Pablo Moulet Fernández, Carlos Camacho Martín,
  Ángela Escribano Marcos, Laura María Via Alba — **Grupo A (frontend)** y **Grupo B
  (backend)**.
- **Testers (2):** Nadia Kerre, Lucía Zúñiga Sánchez.

## Estructura del repositorio

```
src/backend/     Backend (Python / FastAPI): datos y avisos
src/emisor/      Emisor de avisos (Cloudflare Worker): cron + Firebase
src/frontend/    Aplicación móvil (Flutter)
Análisis/        Casos de uso (CU-01 … CU-14) y diagramas
Diseño/          Maquetas de interfaz
Documentación/   Documentación oficial del proyecto (PDFs y actas)
docs/            Documentos de trabajo (pliego, propuestas y preguntas)
```

La documentación oficial sigue la clasificación de `Documentación/Tipos_Documentación.md`:
**gestión**, **requisitos y análisis**, **diseño**, **desarrollo**, **pruebas** y
**entrega**.

## Tecnología

| Parte | Tecnología |
|---|---|
| Backend | Python + **FastAPI**; **SQLite**; avisos con **Firebase Cloud Messaging (FCM)** |
| Emisor de avisos | **Cloudflare Workers** (cron cada minuto) + KV; firma el push con la clave de servicio |
| App móvil | **Flutter** (Android como mínimo; iPhone deseable) |
| Datos | Servicio web **JSON** del ROA (entorno de pruebas durante el desarrollo) |

## Cómo ejecutar

### Backend

```bash
cd src/backend
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
pytest                                    # 58 pruebas
uvicorn Api:app --host 0.0.0.0 --port 8000   # desde app/list/
```

Expone `/terremotos` con el sobre `{stale, generated, edad_s, eventos}` (RD-06).

El emisor de avisos **no** necesita este backend encendido: vive en Cloudflare
(`src/emisor/`, ver su README) y su cron consulta el ROA por su cuenta.

### App móvil

```bash
cd src/frontend
flutter pub get
flutter run
```

La app consulta el ROA directamente por defecto; no hace falta servidor. Detalles
de compilación, modos y pruebas en `src/frontend/README.md`.

## Estado actual (2 de diciembre de 2026)

Lo que ya funciona y está probado en un móvil real:

- **Avisos push** de punta a punta: cron de Cloudflare → FCM → móvil, con el
  portátil apagado y fuera del circuito.
- **Datos reales del ROA**, sin servidor propio: la app consulta, cachea y
  avisa cuando lo que muestra no está al día (RD-06).
- **Lista**, ficha del terremoto, filtros por periodo, magnitud y zona (con las
  zonas reales del ROA), ajustes, aviso legal y mapa con costa real, zoom y
  desplazamiento.
- **APK** instalable para probar (`es.uca.sismo`, Android 7+).

**Ubicación del usuario** (RF-09, RF-13), opcional: te marca en el mapa y la ficha
  dice a qué distancia ha sido el terremoto. Se pide solo si la activas, es aproximada,
  vive solo en memoria y nunca se envía (RNF-13). *Pendiente de probar en móvil real.*

Pendiente: estaciones reales (RF-10), avisos por zona (RF-17), iPhone y firma de
publicación.

El detalle de los últimos cambios, con el porqué de cada uno, está en
`docs/cambios_2026-12-02.md`.

## El servicio de datos del ROA

Durante el desarrollo se trabaja contra el **entorno de pruebas**
(`alertes.roa.es` = `http://150.214.94.17:20000`); **nunca** se accede a los
sistemas de producción del Observatorio (**RD-02**).

El endpoint que usa la aplicación es:

```
GET /api/ultimos?dias=7&mmin=1&limit=…&tipo=todos
```

- `dias` — periodo hacia atrás. `mmin` — magnitud mínima. `limit` — número de eventos.
- `tipo=todos` incluye también explosiones; sin él, solo terremotos.
- Devuelve un sobre: `{generated, stale, age_s, dias, n, eventos}`. **`stale`** dice si el
  ROA lleva tiempo sin recibir datos: si es `true`, lo que se ve puede no estar al día
  (**RD-06**).
- Cada evento trae 23 campos; el parser se queda con los que pide **RD-03** (`id`, `time`
  UTC ISO-8601, `lat`, `lon`, `depth` en km, `mag`, `mag_type`, `zona`, `updated`) y con
  `type` (que puede llegar a `null`).
- **Límite de uso: una consulta por minuto** (**RNF-09**). Soporta **ETag**/**If-None-Match**
  y contesta `304` si nada ha cambiado; Android lo aprovecha, la web no (ver nota abajo).

Notas que costaron tiempo:

- **No contesta al preflight `OPTIONS`**: desde el navegador no se puede mandar
  `If-None-Match` ni cabeceras propias, así que en web se consulta sin ETag.
- El JSON se versiona como *fixture* en `tests/fixtures/ultimos.json` para las pruebas.

> **Pendiente con el informático del ROA:** falta la **lista de estaciones** que pide RD-03;
> las del mapa son de demostración.

## Zonas y avisos

- **Zonas:** el ROA no da identificadores de zona; el nombre (`zona`) viene en cada evento.
  La app usa esos nombres tal cual (no una lista fija) para el filtro de **la lista**.
- **Avisos:** por **Firebase Cloud Messaging**, con *topics* de magnitud: `mg_mayor_1`,
  `mg_mayor_2` y `mg_mayor_3`. El usuario elige su umbral en Ajustes y la app se suscribe al
  topic correspondiente; el emisor manda el aviso a todos los niveles que cubre el terremoto.
  Son **tres niveles fijos**, no hay avisos más finos, y la interfaz lo dice así.
- **Quién los emite:** el Worker de Cloudflare de `src/emisor/` (cron cada minuto, estado en
  KV). No depende de que ningún ordenador esté encendido. La clave de servicio de Firebase
  vive como **secreto del Worker**, nunca en el repositorio ni en el APK (**RNF-16**).
  Reglas, despliegue, cupos y diagnóstico: `src/emisor/README.md`.
- **Avisos por zona (RF-17): sigue pendiente.** Requiere la rejilla de celdas y la posición
  del usuario; es una decisión de equipo. Hoy la zona filtra la lista, no los avisos. Las
  alternativas están en `docs/propuesta_notificaciones_topics.md`.

## Documentación del código

Los módulos llevan una cabecera al principio del fichero con su papel, y las clases y
funciones públicas que no son evidentes tienen su *docstring*. Además:

| Documento | Qué cuenta |
|---|---|
| `src/emisor/README.md` | **Avisos**: cuándo avisa, topics, despliegue del Worker, cupos y problemas. |
| `src/frontend/MAPA.md` | Cómo está hecho el mapa (proyección, costa, capas, colores) y cómo tocarlo. |
| `src/frontend/NOTIFICACIONES.md` | Comprobaciones de la primera prueba real de avisos. |
| `docs/diseno_motor_avisos.md` | Diseño del motor de avisos del backend de pruebas. |
| `docs/alta_firebase.md` | Alta del proyecto de Firebase y de la clave de servicio. |

## Retención de datos

- Los terremotos se registran en la aplicación durante **7 días**.
- Pasado ese plazo se puede conservar solo **latitud y longitud** (opcionalmente, para
  mapas de calor de seísmos).
- El ROA facilitará una base de datos con los terremotos de **2026**, a partir de la cual se
  preparará una base propia de estructura similar.

## Requisitos y prioridades

El cliente **prioriza una aplicación sencilla que funcione** frente a una muy completa que
falle. Clasificación del pliego:

- **Imprescindible:** lista (RF-01 a RF-05), ficha (RF-11, RF-12, RF-14), avisos (RF-16 a
  RF-19), imagen corporativa (RF-28, RNF-01 a RNF-05), datos (RD-01 a RD-03, RD-05, RD-06),
  restricciones (RS-01 a RS-03) y privacidad (RNF-13 a RNF-16).
- **Importante:** mapa (RF-07, RF-08), filtros (RF-06), zona de los avisos (RF-17),
  información y consejos (RF-24, RF-25), compartir (RF-15) y ajustes (RF-27).
- **Deseable:** *«¿Lo has sentido?»* (RF-21 a RF-23), estaciones en el mapa (RF-10),
  ubicación del usuario (RF-09, RF-13), RF-20, glosario (RF-26), tema oscuro (RNF-06),
  iPhone (RNF-07) e inglés (RNF-12).
- **Fuera del encargo:** alerta sísmica temprana, datos de otras agencias (RS-04) y
  publicación en tiendas sin autorización del ROA (RS-05).

El detalle numerado está en `docs/Pliego_requisitos_app_sismica_ROA.pdf` y en
`Documentación/Documentación de Requisitos y Análisis/Documento_Requisitos_Análisis.pdf`.

## Modelo de análisis

- **14 casos de uso (CU-01 … CU-14):** consultar lista, filtrar, actualizar, mapa, ficha,
  estaciones, compartir, configurar avisos, recibir aviso, *«¿Lo has sentido?»*, información
  del ROA, recomendaciones, glosario y preferencias.
- **Clases principales:** `Terremoto`, `EstacionSismica`, `RespuestaSentido`,
  `ConfigUsuario`, `FiltroTerremotos`, `AvisoLegal`, `GestorApp`, `ParserJSON`,
  `RegistroTerremotos`, `ServicioWebROA`, `GestorAlertas`, `GestorNotifs` y `Notificacion`.

Los diagramas (casos de uso y clases) están en
`Documentación/Documentación de Requisitos y Análisis/`.

## Planificación y entregas

| N.º | Entrega | Fecha |
|---|---|---|
| 1 | Análisis de requisitos y planificación | 13/11/2026 |
| 2 | Maquetas | Semana 6 |
| 3 | Versión intermedia | Semana 8 |
| 4 | Versión final | Semana 12 |
| 5 | Código y documentación | Semana 12 |

La planificación temporal (Gantt), el reparto semanal de tareas y el seguimiento están en
`Documentación/Documentación de Gestión del Proyecto/Documento_Gestión_Proyecto_01.pdf`.

## Privacidad y seguridad

- La **ubicación** del usuario se usa **solo en el móvil** (filtrar y calcular distancias);
  únicamente se envía al responder a *«¿Lo has sentido?»* y con su permiso (**RNF-13**).
- **No se recogen datos personales**; hay una política de privacidad acorde con el **RGPD**.
- En la versión final, todas las comunicaciones van **cifradas (HTTPS)**.
- **Ninguna contraseña ni clave** del ROA puede quedar escrita en el código ni en el
  repositorio (**RNF-16**): las credenciales van en `.env` (ver `src/backend/.env.example`).

## Identidad visual

- Paleta basada principalmente en **azul y blanco**, tomando como referencia los colores de
  la web del **Ministerio de Defensa**.
- Se incorporarán los **logotipos del ROA y de la Armada** cuando los facilite el cliente
  (pendientes de recibir).

## Reuniones y próximos pasos

Las actas están en `Documentación/Actas de Reunión/`. Destacado:

- El servicio solo da el último terremoto → **pedir lista por periodo y estaciones**.
- El cuestionario *«¿Lo has sentido?»* se remitirá por **correo electrónico** (dirección por
  confirmar).
- **Reunión técnica con el informático del ROA** para aclarar el JSON, las zonas, la base de
  datos de 2026 y el envío del cuestionario.
- El equipo puede plantear dudas al teniente por correo o WhatsApp.

## Contribuir

- **Ramas por funcionalidad** y **pull requests** hacia `master`.
- Respetad el ámbito asignado: cada rol toca lo suyo.
- Nada de `push --force` sobre `master`.

---

*Documentos de trabajo en `docs/`: propuesta de avisos, preguntas para el cliente, el pliego
de requisitos y el registro de cambios (`cambios_2026-12-02.md`).*
