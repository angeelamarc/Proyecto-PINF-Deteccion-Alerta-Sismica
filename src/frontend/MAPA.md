# El mapa

Cómo está hecho el mapa de `lib/screens/map_screen.dart` y
`lib/layout/map_painter.dart`, por qué se hizo así y cómo se toca sin romperlo.

No usa ningún plugin de mapas ni teselas de ningún servicio: es un `CustomPaint`
con una proyección propia y la costa dibujada como polígonos. Funciona sin
conexión y no depende de ninguna API de pago.

---

## 1. Ventana geográfica

```dart
const double mapaLonMin = -11, mapaLonMax = 6;
const double mapaLatMin = 28,  mapaLatMax = 45;
```

Es la zona que publica el ROA en su día a día: península, Baleares, Estrecho,
norte de Marruecos y Argelia, y el Golfo de Cádiz. Todo lo que cae fuera
(`estaEnMapa()`) no se dibuja.

## 2. Proyección y escena

Equirectangular corregida por el coseno de la latitud media:

```dart
final double _factorLon = cos((mapaLatMin + mapaLatMax) / 2 * pi / 180); // 0,804

Offset proyectar(double lat, double lon) => Offset(
      (lon - mapaLonMin) * 60 * _factorLon,   // x
      (mapaLatMax - lat) * 60,                // y
    );
```

- 60 px lógicos por grado de latitud; en longitud se multiplica por `cos(36,5°)`
  para que España no salga estirada.
- La escena mide **820 × 1020** px lógicos (`escenaMapa`). Es fija: el zoom no
  recalcula coordenadas, solo transforma el lienzo.
- Con 17° de lado el error frente a una proyección conforme es despreciable, y a
  cambio el código se queda en una multiplicación. Es un mapa **de referencia**,
  no cartográfico: no hay escala ni datum.

## 3. La costa

`lib/resources/data/costa.dart` es una constante con los anillos de tierra
(`List<List<List<double>>>`, pares `[lon, lat]`), recortados a la ventana: 32 KB.

**La costa sale de los mismos polígonos que los límites administrativos.** Es la
lección de haberlos tomado de dos datasets distintos: con `ne_50m_land` para la
costa y `ne_10m_admin_1_states_provinces` para los límites, el litoral es dos
simplificaciones distintas de la misma cosa, así que el borde de una provincia
que llega al mar trazaba una segunda línea a unos cientos de metros de la costa
o se metía en el agua. No hay ajuste de tolerancia que arregle eso: tienen que
salir de la misma geometría.

Por eso `tools/generar_costa.py` une ahora los polígonos de
`ne_10m_admin_1_states_provinces` de España, Portugal, Marruecos, Francia y
Argelia (10m, dominio público) y los simplifica **con la misma tolerancia que
`generar_fronteras.py`** (`0.004°`, ~450 m). Los bordes se recortan contra esa
tierra retirada 170 m hacia dentro, solo para que no repinten la costa.

Para regenerar las dos capas:

```bash
python3 -m venv /tmp/geoenv && /tmp/geoenv/bin/pip install shapely
curl -o /tmp/ne10_admin1.geojson \
  https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/ne_10m_admin_1_states_provinces.geojson
/tmp/geoenv/bin/python tools/generar_costa.py
/tmp/geoenv/bin/python tools/generar_fronteras.py
```

`pip install --user shapely` está bloqueado en esta máquina por PEP 668 (entorno
gestionado); de ahí el venv aparte.

## 4. Zoom y desplazamiento

```dart
InteractiveViewer(
  transformationController: _vista,
  constrained: false,      // la escena manda su propio tamaño
  minScale: 0.4,
  maxScale: 8,
  child: SizedBox(width: escenaMapa.width, height: escenaMapa.height, ...),
)
```

- `_vista` es un `TransformationController`; los botones `+`/`−` lo modifican
  haciendo zoom **sobre el centro de la pantalla**
  (`translate(c) · scale(f) · translate(-c)`).
- El `GestureDetector` del toque va **dentro** del visor, así que
  `d.localPosition` ya viene en coordenadas de escena: acertar un epicentro no
  depende del zoom. El radio de acierto se mide en píxeles de pantalla
  (`26 / escala`, mínimo 12) y se compara en unidades de escena.
- `AnimatedBuilder` sobre `_vista` repasa la escala al pintor en cada gesto, para
  que textos y marcas conserven su tamaño en pantalla (`1 / k`).

### Encuadre inicial

`_encajar()` usa `_cajaDeSismos()`: la caja que contiene los seísmos visibles más
1,4° de margen, recortada a la ventana. Si no hay seísmos, `_verTodo()` encaja la
ventana completa. Se descartaron las dos alternativas obvias: «contener» deja
franjas de mar sin rejilla a los lados y «cubrir» se come media península en una
pantalla de móvil.

## 5. Límites administrativos

`lib/resources/data/fronteras.dart` (88 KB) trae dos capas, generadas por
`tools/generar_fronteras.py` a partir de Natural Earth 10m
`ne_10m_admin_1_states_provinces` (dominio público):

- **Comunidades autónomas** (17 + Ceuta y Melilla): se obtienen **disolviendo**
  con shapely las provincias que las forman, porque Natural Earth no las trae
  como capa propia. Se dibujan siempre, con trazo de 1,3.
- **Provincias** españolas y divisiones de primer nivel de Portugal, Marruecos,
  Francia y Argelia: trazo fino, y **solo a partir de 1,25 de zoom**, porque en
  la vista general son ruido.

Los nombres de las comunidades aparecen a partir de 1,6 de zoom, en el punto
representativo de cada una.

Dos cosas hay que hacer bien en el generador o se ve el defecto al instante:

1. **Unir las líneas antes de simplificar.** Simplificando el borde de cada
   polígono por separado, la misma frontera se mueve distinto en cada lado y
   quedan dos líneas descuadradas entre comunidades vecinas.
2. **Misma fuente y misma tolerancia para costa y límites.** Con la costa de
   `ne_50m_land`, el borde de cada provincia (10m) trazaba una línea paralela al
   litoral o se metía en el agua: son dos simplificaciones distintas de la misma
   costa. Ahora los dos ficheros salen de `ne_10m_admin_1_states_provinces` con
   la misma tolerancia, y los bordes se recortan contra esa misma tierra. Se
   verifica que 0 de los ~5.000 vértices de borde caen fuera de la costa
   dibujada.

Los trazados se construyen **una sola vez** (`final` de nivel superior, que en
Dart es perezoso) y el pintor solo los dibuja: son ~5.800 puntos y
reconstruirlos en cada fotograma del arrastre se nota.

Para regenerarlos (si cambia la ventana o el nivel de detalle):

```bash
/tmp/geoenv/bin/python tools/generar_fronteras.py
```

Necesita `/tmp/ne10_admin1.geojson` y `/tmp/ne50.geojson` (el mismo de la
costa). Los nombres de provincia del mapa `COMUNIDADES` están contrastados con
el dataset: si se escribe mal uno, el script falla en vez de dibujar la
comunidad incompleta.

## 6. Capas del pintor

En orden: mar → rejilla de 1° → costa (relleno + borde) → **límites
administrativos** → nombres (ESPAÑA, MARRUECOS, ARGELIA, Mar Mediterráneo,
Océano Atlántico, Golfo de Cádiz, y las comunidades al acercarse) → estaciones
(triángulos, demo) → seísmos → usuario.

Los seísmos se colorean **solo** por antigüedad, con la escala violeta de la
maqueta aprobada (`Diseño/Pantalla principal/App_Sismos_ROA.html`), y el tamaño
crece con la magnitud. La magnitud nunca cambia el color:

| Edad | Relleno | Borde |
|---|---|---|
| < 24 h | `#5B21B6` | `#3B0764` |
| < 72 h | `#8B5CF6` | `#4C1D95` |
| < 168 h | `#C4B5FD` | `#5B21B6` |
| más | `#DDD6FE` | `#8B5CF6` |

El radio crece con la magnitud (`3 + mag * 2,6`). Revisado = aro continuo;
provisional = aro discontinuo de 12 arcos, con el borde de su tramo de edad.
La paleta vive en `paletaAntiguedad()` y tiene test propio
(`test/mapa_colores_test.dart`).

## 7. Controles, periodo y barra del sistema

El mapa tiene su **propio selector de periodo** (24 h / 7 días / 30 días),
inicializado con el de la portada pero independiente: se puede mirar la última
semana sin cambiar el filtro de la lista. Cambiar de periodo **no toca la
vista**: se mantienen el zoom y la posición, que es lo que se espera al
comparar dos periodos. La magnitud mínima y la zona sí se comparten, porque son
el mismo filtro de datos (`gestor.filtradosCon(periodo)`).

Todo control colocado a distancia fija del borde suma `huecoSistema(context)`
(`MediaQuery.viewPadding.bottom`), porque con los tres botones de Android la
barra del sistema se dibuja **encima** de la app: sin eso, el aviso del pie, el
zoom y el botón de ubicación quedan debajo y no se pueden pulsar. El mapa en sí
sigue a sangre; solo suben los controles.

La leyenda empieza **recogida** (un botón `legend_toggle`) porque abierta ocupa
media pantalla en un móvil.

## 8. Qué no hace

- No descarga teselas: no hay mapa mundial ni detalle por debajo de ~450 m.
- No hay escala gráfica ni coordenadas en pantalla.
- Las estaciones son datos de demostración (RF-10 pendiente).
- «Mi ubicación» no está integrado: avisa con un mensaje (RF-09, RF-13).
- No se puede girar el mapa ni inclinarlo, a propósito: para leer epicentros
  solo estorba.

## 9. Cómo se comprobó

- `flutter analyze` limpio y `flutter test` en verde, incluido
  `test/hueco_sistema_test.dart`, que simula un móvil de 390×844 con 48 px de
  barra de sistema y comprueba que los controles quedan por encima.
- En navegador (Brave, emulación de móvil 390×844): encuadre inicial, zoom con
  botones, arrastre y apertura de la hoja del epicentro.
- La geografía se contrastó a ojo contra la costa real: Estrecho, Baleares,
  Cabo de San Vicente y Golfo de Cádiz caen donde tienen que caer.
