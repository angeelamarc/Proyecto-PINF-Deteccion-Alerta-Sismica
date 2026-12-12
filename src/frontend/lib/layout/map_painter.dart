// Pintor del mapa: proyección equirectangular propia, costa y límites desde
// polígonos del repo (sin teselas ni APIs de pago) y los epicentros.
//
// Codificación visual fijada por la maqueta aprobada (ver MAPA.md):
// **color = antigüedad** (escala violeta) y **tamaño = magnitud**;
// el aro discontinuo marca los eventos provisionales (RS-03).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:frontend/resources/data/costa.dart';
import 'package:frontend/resources/data/fronteras.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/theme/app_theme.dart';

// ---------------------------------------------------------------------------
// Ventana geográfica y proyección
// ---------------------------------------------------------------------------
//
// El mapa cubre la zona que publica el ROA. Se dibuja en una "escena" de tamaño
// fijo y la vista (zoom y desplazamiento) la aplica InteractiveViewer, así que
// el pintor siempre trabaja en las mismas coordenadas y no hay que recalcular
// nada al mover el mapa.
//
// La proyección es equirectangular corregida por el coseno de la latitud media:
// con 17° de lado el error frente a una proyección conforme es despreciable y
// el código se queda en una multiplicación.

const double mapaLonMin = -11, mapaLonMax = 6;
const double mapaLatMin = 28, mapaLatMax = 45;

const double _pxPorGrado = 60;
final double _factorLon =
    math.cos((mapaLatMin + mapaLatMax) / 2 * math.pi / 180);

/// Techo de zoom del mapa. A 60, un kilómetro son ~64 px: en el enjambre de
/// Granada los epicentros quedan separados y se pueden tocar uno a uno. Los
/// trazos se dividen entre la escala (`fino = 1/k`), así que se ven igual de
/// finos a cualquier aumento.
const double escalaMaxima = 60;

/// Tamaño de la escena del mapa, en píxeles lógicos.
Size get escenaMapa => Size(
      (mapaLonMax - mapaLonMin) * _pxPorGrado * _factorLon,
      (mapaLatMax - mapaLatMin) * _pxPorGrado,
    );

/// Pasa latitud/longitud a coordenadas de la escena.
Offset proyectar(double lat, double lon) => Offset(
      (lon - mapaLonMin) * _pxPorGrado * _factorLon,
      (mapaLatMax - lat) * _pxPorGrado,
    );

/// Compatibilidad con la ficha: centro del mapa de un punto concreto.
Offset posicionMapa(double lat, double lon) => proyectar(lat, lon);

/// ¿Cae ese epicentro dentro de la ventana del mapa? Los del ROA pueden venir
/// fuera (Argelia profunda, Atlántico): esos no se dibujan.
bool estaEnMapa(double lat, double lon) =>
    lat >= mapaLatMin && lat <= mapaLatMax && lon >= mapaLonMin && lon <= mapaLonMax;

// ---------------------------------------------------------------------------
// Límites administrativos
// ---------------------------------------------------------------------------
//
// Los trazados se construyen una sola vez (los `final` de nivel superior en
// Dart son perezosos) y el pintor solo los dibuja: reconstruir 10.000 segmentos
// en cada fotograma del arrastre sí se nota.

/// Convierte una lista de polilíneas [lon, lat] en un único `Path` ya
/// proyectado. Se hace una vez por capa, no por fotograma.
Path _trazadoDe(List<List<List<double>>> lineas) {
  final camino = Path();
  for (final linea in lineas) {
    if (linea.isEmpty) continue;
    final inicio = proyectar(linea.first[1], linea.first[0]);
    camino.moveTo(inicio.dx, inicio.dy);
    for (var i = 1; i < linea.length; i++) {
      final p = proyectar(linea[i][1], linea[i][0]);
      camino.lineTo(p.dx, p.dy);
    }
  }
  return camino;
}

/// Dos capas de límites ya proyectadas: las comunidades siempre, las provincias
/// al acercarse (ver `MapaPainter.paint`).
final Path _trazadoComunidades = _trazadoDe(fronterasComunidades);
final Path _trazadoProvincias = _trazadoDe(fronterasProvincias);

// ---------------------------------------------------------------------------
// Pintor
// ---------------------------------------------------------------------------

/// Paleta del mapa: **color = antigüedad** (escala violeta de la maqueta
/// aprobada, `Diseño/Pantalla principal/App_Sismos_ROA.html`) y
/// **tamaño = magnitud**. La magnitud nunca cambia el color.
({Color relleno, Color borde, int alfa}) paletaAntiguedad(double horas) => horas < 24
    ? (relleno: const Color(0xFF5B21B6), borde: const Color(0xFF3B0764), alfa: 230)
    : horas < 72
        ? (relleno: const Color(0xFF8B5CF6), borde: const Color(0xFF4C1D95), alfa: 217)
        : horas < 168
            ? (relleno: const Color(0xFFC4B5FD), borde: const Color(0xFF5B21B6), alfa: 235)
            : (relleno: const Color(0xFFDDD6FE), borde: const Color(0xFF8B5CF6), alfa: 235);

/// Centro del mapa cuando la ficha enfoca un epicentro. Si el terremoto cae
/// fuera de la ventana (Atlántico, Argelia profunda), la cámara se pega al
/// borde **teniendo en cuenta lo que abarca el encuadre**: centrar en el borde
/// dejaba media escena fuera y la vista previa salía en azul liso.
Offset focoAjustado(Offset punto, Size lienzo, double escala) {
  final e = escenaMapa;
  final mx = lienzo.width / (2 * escala);
  final my = lienzo.height / (2 * escala);
  final x = e.width <= 2 * mx ? e.width / 2 : punto.dx.clamp(mx, e.width - mx);
  final y = e.height <= 2 * my ? e.height / 2 : punto.dy.clamp(my, e.height - my);
  return Offset(x, y);
}

/// Pinta el mapa en coordenadas de escena, en este orden: mar, rejilla de un
/// grado, costa, límites administrativos, topónimos, estaciones, seísmos y el
/// usuario. La vista (zoom y desplazamiento) no se toca aquí: la aplica el
/// `InteractiveViewer` de `MapaPage`.
class MapaPainter extends CustomPainter {
  final List<Terremoto> quakes;
  final List<EstacionSismica> estaciones;
  final bool verEstaciones, dark;

  /// Dibuja comunidades autónomas (y provincias al acercarse).
  final bool verLimites;

  /// Si no es nulo, el mapa se centra en ese punto y hace zoom (ficha).
  final Offset? focus;
  final Offset? usuario;
  final String? selId;

  /// Escala a la que se está viendo la escena. Sirve para que los textos y las
  /// marcas conserven su tamaño en pantalla al hacer zoom.
  final double escala;

  MapaPainter(this.quakes, this.estaciones, this.verEstaciones, this.dark,
      {this.focus, this.usuario, this.selId, this.escala = 1, this.verLimites = true});

  Color get _mar => dark ? const Color(0xFF0B1B2E) : const Color(0xFFD6E6F2);
  Color get _tierra => dark ? const Color(0xFF26323F) : const Color(0xFFF3F1EA);
  Color get _borde =>
      dark ? const Color(0xFF475569) : const Color(0xFFB9C4C9);
  Color get _reja =>
      dark ? const Color(0xFF16304B) : const Color(0xFFBFD3E2);

  void _texto(Canvas c, String t, Offset p, double fs, {Color? color}) {
    final tp = TextPainter(
        text: TextSpan(
            text: t,
            style: TextStyle(
                fontSize: fs,
                fontWeight: FontWeight.w600,
                letterSpacing: fs * 0.04,
                color: color ??
                    (dark ? const Color(0xFF7D8FA3) : const Color(0xFF7A8794)))),
        textDirection: TextDirection.ltr)
      ..layout();
    tp.paint(c, p - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _mar);

    // Escala efectiva: la de la vista o, en la ficha, la de un encuadre de
    // 1,6° de alto alrededor del epicentro.
    final foco = focus == null
        ? null
        : focoAjustado(focus!, size, size.height / (1.6 * _pxPorGrado));
    final zoomFicha =
        foco == null ? null : size.height / (1.6 * _pxPorGrado);
    final k = zoomFicha ?? escala;
    final fino = 1 / k;

    canvas.save();
    if (foco != null) {
      canvas.translate(size.width / 2, size.height / 2);
      canvas.scale(zoomFicha!);
      canvas.translate(-foco.dx, -foco.dy);
      // El recorte va en coordenadas de escena (la cámara ya está aplicada), así
      // que tiene que estar centrado en `foco`: puesto en (-foco.dx, -foco.dy)
      // se desplazaba un cuadro entero y el mapa salía en blanco o descuadrado.
      canvas.clipRect(Rect.fromCenter(
          center: foco,
          width: size.width / zoomFicha,
          height: size.height / zoomFicha));
    } else {
      canvas.clipRect(Offset.zero & size);
    }

    // Rejilla de un grado.
    final reja = Paint()
      ..color = _reja.withAlpha(dark ? 90 : 120)
      ..strokeWidth = fino;
    // Se traza de sobra por los cuatro lados: el recorte se queda con lo que
    // entra en pantalla, y así vale igual para el mapa grande (canvas del tamaño
    // de la escena) que para la vista previa de la ficha (canvas de 200 px).
    const generoso = 3000.0;
    for (double lon = mapaLonMin; lon <= mapaLonMax; lon++) {
      final x = proyectar(mapaLatMin, lon).dx;
      canvas.drawLine(
          Offset(x, -generoso), Offset(x, escenaMapa.height + generoso), reja);
    }
    for (double lat = mapaLatMin; lat <= mapaLatMax; lat++) {
      final y = proyectar(lat, mapaLonMin).dy;
      canvas.drawLine(
          Offset(-generoso, y), Offset(escenaMapa.width + generoso, y), reja);
    }

    // Costa real (Natural Earth).
    final tierra = Paint()..color = _tierra;
    final borde = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1 * fino
      ..color = _borde;
    for (final anillo in costa) {
      if (anillo.isEmpty) continue;
      final camino = Path();
      var primero = true;
      for (final punto in anillo) {
        final p = proyectar(punto[1], punto[0]);
        if (primero) {
          camino.moveTo(p.dx, p.dy);
          primero = false;
        } else {
          camino.lineTo(p.dx, p.dy);
        }
      }
      camino.close();
      canvas.drawPath(camino, tierra);
      canvas.drawPath(camino, borde);
    }

    // Límites administrativos. Las comunidades van siempre (son la referencia
    // para situar un seísmo); las provincias solo al acercarse, porque en la
    // vista general son ruido.
    if (verLimites) {
      if (k >= 1.25) {
        canvas.drawPath(
            _trazadoProvincias,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.7 * fino
              ..color = (dark ? const Color(0xFF64748B) : const Color(0xFF8CA0B3))
                  .withAlpha(120));
      }
      canvas.drawPath(
          _trazadoComunidades,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3 * fino
            ..color = (dark ? const Color(0xFF7D8FA3) : const Color(0xFF6C8296))
                .withAlpha(190));
    }

    // Nombres. Se dibujan grandes en la escena y se dividen por el zoom para
    // que en pantalla midan siempre lo mismo.
    final fs = 11 / k;
    _texto(canvas, 'ESPAÑA', proyectar(39.6, -4.8), fs);
    _texto(canvas, 'MARRUECOS', proyectar(32.6, -6.4), fs);
    _texto(canvas, 'ARGELIA', proyectar(35.2, 4.5), fs);
    _texto(canvas, 'Mar Mediterráneo', proyectar(36.1, 2.2), fs * 0.92);
    _texto(canvas, 'Océano Atlántico', proyectar(35.2, -8.0), fs * 0.85);
    _texto(canvas, 'Golfo de Cádiz', proyectar(35.9, -7.6), fs * 0.85);

    // Nombres de las comunidades, solo cuando hay zoom para leerlos.
    if (verLimites && k >= 1.6) {
      for (final c in nombreComunidad) {
        _texto(canvas, c.$1, proyectar(c.$3, c.$2), fs * 0.78,
            color: dark ? const Color(0xFF93A4B8) : const Color(0xFF5A6C7D));
      }
    }

    if (verEstaciones) {
      for (final e in estaciones.where((e) => estaEnMapa(e.latitud, e.longitud))) {
        final punto = proyectar(e.latitud, e.longitud);
        final r = 6 * fino;
        final p = Path()
          ..moveTo(punto.dx, punto.dy - r)
          ..lineTo(punto.dx + r * 0.85, punto.dy + r * 0.7)
          ..lineTo(punto.dx - r * 0.85, punto.dy + r * 0.7)
          ..close();
        canvas.drawPath(p, Paint()..color = navy);
        canvas.drawPath(
            p,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4 * fino
              ..color = Colors.white);
      }
    }

    for (final q in quakes.where((q) => estaEnMapa(q.lat, q.lon))) {
      final punto = proyectar(q.lat, q.lon);
      // Tamaño = magnitud; color = antigüedad (escala violeta de la maqueta).
      final r = (3 + q.mag * 2.6) * fino;
      final pal = paletaAntiguedad(q.horas);
      canvas.drawCircle(punto, r, Paint()..color = pal.relleno.withAlpha(pal.alfa));
      final borde = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * fino
        ..color = pal.borde;
      if (q.revisado) {
        canvas.drawCircle(punto, r, borde);
      } else {
        // Sin revisar: aro discontinuo, como en la leyenda.
        final bounds = Rect.fromCircle(center: punto, radius: r + 2 * fino);
        for (var i = 0; i < 12; i++) {
          canvas.drawArc(bounds, i * math.pi / 6, math.pi / 12, false, borde);
        }
      }
      if (q.id == selId || focus != null) {
        canvas.drawCircle(
            punto,
            r + 6 * fino,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5 * fino
              ..color = pal.borde);
      }
    }

    if (usuario != null) {
      canvas.drawCircle(usuario!, 6 * fino, Paint()..color = azul);
      canvas.drawCircle(
          usuario!,
          6 * fino,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 * fino
            ..color = Colors.white);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant MapaPainter o) =>
      o.quakes != quakes ||
      o.estaciones != estaciones ||
      o.verEstaciones != verEstaciones ||
      o.verLimites != verLimites ||
      o.dark != dark ||
      o.selId != selId ||
      o.usuario != usuario ||
      o.focus != focus ||
      (o.escala - escala).abs() > 0.001;
}
