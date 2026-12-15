import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/resources/domain/gestor_app.dart';
import 'package:frontend/resources/location/servicio_ubicacion.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/screens/ficha_screen.dart';

/// Proveedor falso: devuelve lo que le digamos, sin GPS ni diálogos.
class _Falso implements ProveedorUbicacion {
  ResultadoUbicacion resultado;
  _Falso(this.resultado);
  @override
  Future<ResultadoUbicacion> obtener() async => resultado;
  @override
  Future<void> abrirAjustes() async {}
}

Terremoto _quakeEn(double lat, double lon) {
  final ahora = DateTime.now().toUtc();
  return Terremoto('t1', ahora, lat, lon, 10, 3.0, 'mbLg', 'Zona', true, ahora);
}

void main() {
  group('distanciaEntreKm (haversine)', () {
    test('un punto consigo mismo está a 0 km', () {
      expect(distanciaEntreKm(10, 20, 10, 20), 0);
    });

    test('un grado de longitud en el ecuador son ~111,2 km', () {
      expect(distanciaEntreKm(0, 0, 0, 1), closeTo(111.2, 0.1));
    });

    test('San Fernando - Madrid, ~490 km', () {
      expect(distanciaEntreKm(36.4630, -6.1980, 40.4168, -3.7038),
          closeTo(490.3, 1.0));
    });

    test('es simétrica', () {
      final ida = distanciaEntreKm(36.4, -6.2, 37.2, -3.6);
      final vuelta = distanciaEntreKm(37.2, -3.6, 36.4, -6.2);
      expect(ida, closeTo(vuelta, 1e-9));
    });
  });

  group('GestorApp y ubicación', () {
    late GestorApp g;
    setUp(() => g = GestorApp());

    test('sin activar, no hay distancia (la ficha no la enseña)', () {
      expect(g.distanciaKm(_quakeEn(37, -3)), isNull);
    });

    test('al activar con éxito, se calcula la distancia', () async {
      g.proveedorUbicacion = _Falso(ResultadoUbicacion(EstadoUbicacion.disponible,
          PosicionUsuario(36.4630, -6.1980, DateTime.now())));
      final e = await g.activarUbicacion();
      expect(e, EstadoUbicacion.disponible);
      expect(g.config.ubicacion, isTrue);
      expect(g.distanciaKm(_quakeEn(40.4168, -3.7038)), closeTo(490.3, 1.0));
    });

    test('si se deniega el permiso, el ajuste queda apagado', () async {
      g.proveedorUbicacion =
          _Falso(const ResultadoUbicacion(EstadoUbicacion.permisoDenegado));
      final e = await g.activarUbicacion();
      expect(e, EstadoUbicacion.permisoDenegado);
      expect(g.config.ubicacion, isFalse);
      expect(g.posicionUsuario, isNull);
      expect(g.distanciaKm(_quakeEn(37, -3)), isNull);
    });

    test('al desactivar se olvida la posición (RNF-13)', () async {
      g.proveedorUbicacion = _Falso(ResultadoUbicacion(EstadoUbicacion.disponible,
          PosicionUsuario(36.4, -6.2, DateTime.now())));
      await g.activarUbicacion();
      g.desactivarUbicacion();
      expect(g.posicionUsuario, isNull);
      expect(g.config.ubicacion, isFalse);
      expect(g.distanciaKm(_quakeEn(37, -3)), isNull);
    });

    test('cada estado tiene un mensaje para el usuario', () {
      for (final e in EstadoUbicacion.values) {
        expect(textoEstadoUbicacion(e), isNotEmpty);
      }
    });
  });

  group('ficha y distancia (RF-13)', () {
    testWidgets('la distancia aparece solo si hay ubicación', (tester) async {
      final q = _quakeEn(36.4630, -6.1980); // San Fernando
      gestor
        ..config.ubicacion = false
        ..posicionUsuario = null;
      await tester.pumpWidget(MaterialApp(home: FichaPage(q)));
      await tester.pump();
      expect(find.textContaining('de tu ubicación'), findsNothing);

      gestor
        ..config.ubicacion = true
        ..posicionUsuario =
            PosicionUsuario(40.4168, -3.7038, DateTime.now()); // Madrid
      await tester.pumpWidget(MaterialApp(home: FichaPage(q)));
      await tester.pump();
      expect(find.textContaining('de tu ubicación'), findsOneWidget);
      expect(find.textContaining('490'), findsOneWidget);
    });
  });
}
