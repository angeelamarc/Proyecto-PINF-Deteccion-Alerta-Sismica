// Pantalla del mapa: `InteractiveViewer` sobre la escena fija de `MapaPainter`,
// selector de periodo propio, leyenda, estaciones y hoja con la ficha rápida
// del epicentro tocado.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:frontend/resources/domain/gestor_app.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/location/servicio_ubicacion.dart';
import 'package:frontend/resources/theme/app_theme.dart';
import 'package:frontend/layout/common_widgets.dart';
import 'package:frontend/resources/navigation.dart';
import 'package:frontend/layout/map_painter.dart';

// Pintor del aro de estado: círculo completo si el terremoto está revisado,
// 12 arcos (como en el mapa) si es provisional.
class _AroPainter extends CustomPainter {
  final bool discontinuo;
  final Color color;
  const _AroPainter({required this.discontinuo, required this.color});
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;
    if (discontinuo) {
      final step = 2 * math.pi / 12;
      final arc = step * 0.5;
      for (int i = 0; i < 12; i++) {
        canvas.drawArc(
            Rect.fromCircle(center: center, radius: radius), i * step, arc,
            false, paint);
      }
    } else {
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AroPainter old) =>
      old.discontinuo != discontinuo || old.color != color;
}

Widget _punto(BuildContext context, bool discontinuo, String texto) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CustomPaint(
        size: const Size(14, 14),
        painter: _AroPainter(
            discontinuo: discontinuo, color: mutedOf(context)),
      ),
      const SizedBox(width: 6),
      Text(texto, style: const TextStyle(fontSize: 11)),
    ],
  );

class MapaPage extends StatefulWidget {
  const MapaPage({super.key});
  @override
  State<MapaPage> createState() => _MapaPageState();
}

class _MapaPageState extends State<MapaPage> {
  bool estaciones = true;

  /// Límites administrativos (comunidades y, al acercarse, provincias).
  bool _limites = true;

  /// El mapa tiene su propio periodo: no obliga a cambiarlo en la portada
  /// para ver la última semana.
  Periodo _periodo = gestor.periodo;

  Terremoto? sel;

  /// La leyenda ocupa media pantalla en un móvil: empieza recogida y se abre
  /// al tocarla.
  bool _leyenda = false;

  /// Zoom y desplazamiento del mapa.
  final TransformationController _vista = TransformationController();
  Size? _encuadre;

  @override
  void dispose() {
    _vista.dispose();
    super.dispose();
  }

  double get _escala => _vista.value.getMaxScaleOnAxis();

  /// Cámara inicial: encuadra los seísmos que hay ahora, no toda la ventana.
  ///
  /// Es lo que hace cualquier mapa: abrir donde están los datos. Si no hay
  /// seísmos, se ve la ventana geográfica completa.
  void _encajar(Size pantalla) {
    final caja = _cajaDeSismos();
    if (caja == null) {
      _verTodo(pantalla);
      return;
    }
    // El techo de 20 es para un enjambre muy apretado (Granada): si no, salía
    // a escala 6 y los epicentros quedaban pegados unos a otros.
    final s = math
        .min(pantalla.width / caja.width, pantalla.height / caja.height)
        .clamp(0.35, 20.0);
    _vista.value = Matrix4.identity()
      ..translate(pantalla.width / 2 - caja.center.dx * s,
          pantalla.height / 2 - caja.center.dy * s)
      ..scale(s);
  }

  /// Ventana geográfica completa, encajada en la pantalla.
  void _verTodo(Size pantalla) {
    final escena = escenaMapa;
    final s = math.min(pantalla.width / escena.width, pantalla.height / escena.height);
    _vista.value = Matrix4.identity()
      ..translate((pantalla.width - escena.width * s) / 2,
          (pantalla.height - escena.height * s) / 2)
      ..scale(s);
  }

  /// Rectángulo que contiene los seísmos visibles, con margen y sin salirse de
  /// la ventana del mapa.
  Rect? _cajaDeSismos() {
    final dentro = gestor.filtradosCon(_periodo).where((q) => estaEnMapa(q.lat, q.lon)).toList();
    if (dentro.isEmpty) return null;
    var latMin = 90.0, latMax = -90.0, lonMin = 180.0, lonMax = -180.0;
    for (final q in dentro) {
      latMin = math.min(latMin, q.lat);
      latMax = math.max(latMax, q.lat);
      lonMin = math.min(lonMin, q.lon);
      lonMax = math.max(lonMax, q.lon);
    }
    const margen = 1.4; // grados de aire alrededor
    latMin = math.max(mapaLatMin, latMin - margen);
    latMax = math.min(mapaLatMax, latMax + margen);
    lonMin = math.max(mapaLonMin, lonMin - margen);
    lonMax = math.min(mapaLonMax, lonMax + margen);
    final a = proyectar(latMax, lonMin);
    final b = proyectar(latMin, lonMax);
    return Rect.fromPoints(a, b);
  }

  /// Dónde dibujar al usuario, o `null` si no hay posición o cae fuera del mapa.
  Offset? _puntoUsuario() {
    final p = gestor.posicionUsuario;
    if (!gestor.config.ubicacion || p == null || !estaEnMapa(p.lat, p.lon)) return null;
    return proyectar(p.lat, p.lon);
  }

  /// Zoom manteniendo quieto el centro de la pantalla.
  void _zoom(double factor) {
    final pantalla = _encuadre;
    if (pantalla == null) return;
    final actual = _escala;
    final objetivo = (actual * factor).clamp(0.4, escalaMaxima);
    if ((objetivo - actual).abs() < 0.001) return;
    final centro = Offset(pantalla.width / 2, pantalla.height / 2);
    _vista.value = _vista.value.clone()
      ..translate(centro.dx, centro.dy)
      ..scale(objetivo / actual)
      ..translate(-centro.dx, -centro.dy);
  }

  /// Pone el punto `p` (coordenadas de la escena) en el centro de la pantalla
  /// con la escala dada. Es la misma construcción que `_encajar`.
  void _centrarEn(Offset p, double escala) {
    final pantalla = _encuadre;
    if (pantalla == null) return;
    _vista.value = Matrix4.identity()
      ..translate(pantalla.width / 2 - p.dx * escala, pantalla.height / 2 - p.dy * escala)
      ..scale(escala);
  }

  /// Botón «Mi ubicación» (RF-09). Si aún no hay posición, la pide: el usuario
  /// acaba de tocar el botón, así que es el momento de preguntar el permiso.
  Future<void> _irAMiUbicacion() async {
    final mensajes = ScaffoldMessenger.of(context);
    var pos = gestor.posicionUsuario;
    if (!gestor.config.ubicacion || pos == null) {
      final estado = await gestor.activarUbicacion();
      if (!mounted) return;
      if (estado != EstadoUbicacion.disponible) {
        mensajes.showSnackBar(SnackBar(
          content: Text(textoEstadoUbicacion(estado)),
          action: estado == EstadoUbicacion.permisoBloqueado
              ? SnackBarAction(label: 'Ajustes', onPressed: gestor.proveedorUbicacion.abrirAjustes)
              : null,
        ));
        return;
      }
      pos = gestor.posicionUsuario;
    }
    if (pos == null) return;
    if (!estaEnMapa(pos.lat, pos.lon)) {
      mensajes.showSnackBar(const SnackBar(
          content: Text('Estás fuera de la zona que cubre el mapa del ROA.')));
      return;
    }
    // Se acerca, pero sin alejarse si el usuario ya estaba más cerca.
    _centrarEn(proyectar(pos.lat, pos.lon), math.max(_escala, 6.0));
    setState(() {});
  }

  /// El toque llega ya en coordenadas de la escena, así que el zoom no lo
  /// descoloca: no hay que convertir nada a mano.
  void _tocar(Offset punto) {
    final radio = math.max(12.0, 26 / _escala);
    Terremoto? mejor;
    var distancia = radio;
    for (final q in gestor.filtradosCon(_periodo).where((q) => estaEnMapa(q.lat, q.lon))) {
      final d = (proyectar(q.lat, q.lon) - punto).distance;
      if (d < distancia) {
        distancia = d;
        mejor = q;
      }
    }
    setState(() => sel = mejor);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final quakes = gestor.filtradosCon(_periodo);
    return Scaffold(
      appBar: AppBar(title: const Text('Mapa de terremotos'), actions: [
        IconButton(
            tooltip: 'Ver lista',
            icon: const Icon(Icons.format_list_bulleted),
            onPressed: () => Navigator.pop(context)),
      ]),
      body: LayoutBuilder(builder: (context, box) {
        final pantalla = Size(box.maxWidth, box.maxHeight);
        // Hueco de la barra de navegación del sistema: botones, gestos, etc.
        final hueco = huecoSistema(context);
        if (_encuadre != pantalla) {
          _encuadre = pantalla;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _encajar(pantalla);
          });
        }
        return Stack(children: [
          Positioned.fill(
            child: ColoredBox(
              color: dark ? const Color(0xFF0B1B2E) : const Color(0xFFD6E6F2),
              child: InteractiveViewer(
                transformationController: _vista,
                constrained: false,
                minScale: 0.4,
                maxScale: escalaMaxima,
                boundaryMargin: const EdgeInsets.all(160),
                child: SizedBox(
                  width: escenaMapa.width,
                  height: escenaMapa.height,
                  child: GestureDetector(
                    onTapUp: (d) => _tocar(d.localPosition),
                    child: AnimatedBuilder(
                      animation: _vista,
                      builder: (context, _) => Semantics(
                        label: 'Mapa con ${quakes.length} epicentros',
                        child: CustomPaint(
                          size: escenaMapa,
                          painter: MapaPainter(quakes, gestor.estaciones, estaciones, dark,
                              selId: sel?.id,
                              escala: _escala,
                              usuario: _puntoUsuario(),
                              verLimites: _limites),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            top: 12,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _selectorPeriodo(context),
              const SizedBox(height: 8),
              Row(children: [
                _interruptor(context, 'Estaciones', estaciones,
                    (v) => setState(() => estaciones = v)),
                const SizedBox(width: 8),
                _interruptor(context, 'Límites', _limites,
                    (v) => setState(() => _limites = v)),
              ]),
            ]),
          ),
          Positioned(
              right: 12,
              top: 12,
              child: _leyenda
                  ? GestureDetector(onTap: () => setState(() => _leyenda = false), child: _leyendaAbierta(context))
                  : _botonMapa(context, Icons.legend_toggle, 'Leyenda', () => setState(() => _leyenda = true))),
          Positioned(left: 12, bottom: 12 + hueco, child: const _AvisoMapa()),
          // Zoom
          Positioned(
            right: 12,
            bottom: (sel == null ? 84 : 250) + hueco,
            child: Column(children: [
              _botonMapa(context, Icons.add, 'Acercar', () => _zoom(1.6)),
              const SizedBox(height: 8),
              _botonMapa(context, Icons.remove, 'Alejar', () => _zoom(1 / 1.6)),
              const SizedBox(height: 8),
              _botonMapa(context, Icons.center_focus_strong, 'Ver todo el mapa',
                  () => _verTodo(_encuadre ?? pantalla)),
            ]),
          ),
          Positioned(
            right: 12,
            bottom: (sel == null ? 24 : 190) + hueco,
            child: FloatingActionButton.small(
              backgroundColor: cardOf(context),
              foregroundColor: azul,
              tooltip: 'Mi ubicación',
              onPressed: _irAMiUbicacion,
              child: const Icon(Icons.my_location),
            ),
          ),
          if (sel != null) Positioned(left: 0, right: 0, bottom: 0, child: _hoja(context, sel!)),
        ]);
      }),
    );
  }

  /// Selector de periodo del propio mapa. No cambia el de la portada: el mapa
  /// es una vista, y cambiar de fechas ahí no debería reordenar la lista.
  Widget _selectorPeriodo(BuildContext context) => Material(
        color: cardOf(context),
        elevation: 2,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final p in Periodo.values)
              GestureDetector(
                // Cambiar de periodo no toca la vista: se mantienen el zoom y
                // la posición, que es lo que se espera al comparar periodos.
                onTap: () => setState(() => _periodo = p),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                      color: _periodo == p ? azul : Colors.transparent,
                      borderRadius: BorderRadius.circular(16)),
                  child: Text(p.corto,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _periodo == p ? Colors.white : mutedOf(context))),
                ),
              ),
          ]),
        ),
      );

  /// Interruptor de la fila de capas («Estaciones», «Límites»): una casilla y
  /// el texto. No es un `Switch` porque ocupa menos y cabe en una fila.
  Widget _interruptor(BuildContext context, String texto, bool valor, ValueChanged<bool> cambiar) =>
      Material(
        color: cardOf(context),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => cambiar(!valor),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(valor ? Icons.check_box : Icons.check_box_outline_blank,
                  size: 16, color: valor ? azul : mutedOf(context)),
              const SizedBox(width: 6),
              Text(texto,
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );

  /// Botón redondo de los controles del mapa (zoom, centrar, ubicación).
  Widget _botonMapa(BuildContext context, IconData icono, String ayuda, VoidCallback pulsa) =>
      FloatingActionButton.small(
        heroTag: ayuda,
        backgroundColor: cardOf(context),
        // navy sobre tarjeta oscura no se ve: en tema oscuro el icono va claro.
        foregroundColor:
            Theme.of(context).brightness == Brightness.dark ? Colors.white70 : navy,
        tooltip: ayuda,
        onPressed: pulsa,
        child: Icon(icono, size: 20),
      );


  Widget _leyendaAbierta(BuildContext context) {
   Widget fila(Color c, String t) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(t, style: const TextStyle(fontSize: 11)),
          ]),
        );
    Widget aro(double d) => Container(
        width: d,
        height: d,
        margin: const EdgeInsets.only(right: 6),
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: mutedOf(context), width: 1.5)));
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
          color: cardOf(context),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        const Text('Antigüedad', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        fila(const Color(0xFF5B21B6), 'Últimas 24 h'),
        fila(const Color(0xFF8B5CF6), '1–3 días'),
        fila(const Color(0xFFC4B5FD), '3–7 días'),
        fila(const Color(0xFFDDD6FE), 'Más de 7 días'),
        const Text('Magnitud', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [aro(8), aro(14), aro(22)]),
        const SizedBox(height: 10),
        const Text('Estado', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        _punto(context, false, 'Revisado'),
        const SizedBox(width: 14),
        _punto(context, true, 'Provisional'),
      ]),
    );
  }

  /// Hoja inferior con los datos del epicentro tocado.
  Widget _hoja(BuildContext context, Terremoto q) => Container(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + huecoSistema(context)),
        decoration: BoxDecoration(
            color: cardOf(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 16)]),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 14),
          Row(children: [
            MagBadge(q.mag, q.tipo),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(q.zona, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('${fFecha(vista(q))} · ${fHora(vista(q))} · Prof. ${fProf(q.prof)}',
                    style: TextStyle(fontSize: 13, color: mutedOf(context))),
                // RF-13: distancia al epicentro, solo si el usuario dio la ubicación.
                if (gestor.distanciaKm(q) case final d?)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text('A ${fDist(d)} de ti',
                        style: const TextStyle(fontSize: 12.5, color: azul)),
                  ),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: azul, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () => abrirFicha(context, q),
              icon: const Icon(Icons.chevron_right),
              label: const Text('Ver ficha completa'),
              iconAlignment: IconAlignment.end,
            ),
          ),
        ]),
      );
}

class _AvisoMapa extends StatelessWidget {
  const _AvisoMapa();
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
          color: cardOf(context).withOpacity(.92), borderRadius: BorderRadius.circular(10)),
      child: const Text('Mapa de referencia · no apto para localización precisa',
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)));
}
