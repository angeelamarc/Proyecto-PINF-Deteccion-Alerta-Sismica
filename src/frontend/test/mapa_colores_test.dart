import 'dart:ui' show PictureRecorder;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/layout/map_painter.dart';
import 'package:frontend/resources/models/modelos.dart';

// La maqueta aprobada fija la codificación del mapa:
//   color = antigüedad (escala violeta) · tamaño = magnitud
// Si alguien vuelve a poner amarillo/naranja/rojo, este test lo caza.
void main() {
  test('la escala de antigüedad es violeta, no semáforo', () {
    expect(paletaAntiguedad(0).relleno, const Color(0xFF5B21B6), reason: '< 24 h');
    expect(paletaAntiguedad(23.9).relleno, const Color(0xFF5B21B6));
    expect(paletaAntiguedad(24).relleno, const Color(0xFF8B5CF6), reason: '1-3 días');
    expect(paletaAntiguedad(71.9).relleno, const Color(0xFF8B5CF6));
    expect(paletaAntiguedad(72).relleno, const Color(0xFFC4B5FD), reason: '3-7 días');
    expect(paletaAntiguedad(167.9).relleno, const Color(0xFFC4B5FD));
    expect(paletaAntiguedad(168).relleno, const Color(0xFFDDD6FE), reason: '> 7 días');

    // Borde y alfa según la maqueta (.a1/.a2/.a3).
    expect(paletaAntiguedad(1).borde, const Color(0xFF3B0764));
    expect(paletaAntiguedad(48).borde, const Color(0xFF4C1D95));
    expect(paletaAntiguedad(100).borde, const Color(0xFF5B21B6));
  });

  test('la ficha no centra la cámara en el mar', () {
    const lienzo = Size(328, 200);
    const zoom = 200 / (1.6 * 60);

    final dentro = proyectar(36.5, -6.2);
    expect(focoAjustado(dentro, lienzo, zoom).dx, closeTo(dentro.dx, 1e-9));

    // Fuera de la ventana: la cámara se pega al borde más cercano, pero deja
    // que todo el encuadre caiga dentro de la escena (si no, se veía mar).
    final fuera = focoAjustado(proyectar(36.3, -11.5), lienzo, zoom);
    expect(fuera.dx, closeTo(lienzo.width / (2 * zoom), 1e-9));

    final atlantico = focoAjustado(proyectar(30, -40), lienzo, zoom);
    expect(atlantico.dx, closeTo(lienzo.width / (2 * zoom), 1e-9));
  });

  test('pintar con un epicentro fuera de la ventana no rompe', () {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final q = Terremoto('x', DateTime.now().toUtc(), 36.3, -40, 10, 2.0, 'M', 'Atlántico', false, DateTime.now().toUtc());
    MapaPainter([q], const [], false, false, focus: posicionMapa(q.lat, q.lon))
        .paint(canvas, const Size(360, 200));
    recorder.endRecording();
  });
}
