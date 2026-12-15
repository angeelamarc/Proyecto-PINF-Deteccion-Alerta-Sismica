import 'dart:async';
import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';

/// Posición del usuario no se guarda en disco ni se envía a ningún sitio 
class PosicionUsuario {
  final double lat, lon;
  final DateTime momento;
  const PosicionUsuario(this.lat, this.lon, this.momento);
}


enum EstadoUbicacion {
  
  desactivada,

  disponible,

  permisoDenegado,

  permisoBloqueado,

  /// El GPS del móvil está apagado.
  servicioApagado,

  error,
}

/// Resultado de una petición: el estado y, si salió bien, la posición.
class ResultadoUbicacion {
  final EstadoUbicacion estado;
  final PosicionUsuario? posicion;
  const ResultadoUbicacion(this.estado, [this.posicion]);
}

/// para pruebas
abstract class ProveedorUbicacion {
  Future<ResultadoUbicacion> obtener();

  /// Abre los ajustes del sistema
  Future<void> abrirAjustes();
}

class ProveedorGeolocator implements ProveedorUbicacion {
  @override
  Future<ResultadoUbicacion> obtener() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const ResultadoUbicacion(EstadoUbicacion.servicioApagado);
      }

      var permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        // aquí sale el diálogo del sistema. Solo llegamos si el usuario ha pedido la ubicación a propósito 
        permiso = await Geolocator.requestPermission();
      }
      if (permiso == LocationPermission.denied) {
        return const ResultadoUbicacion(EstadoUbicacion.permisoDenegado);
      }
      if (permiso == LocationPermission.deniedForever) {
        return const ResultadoUbicacion(EstadoUbicacion.permisoBloqueado);
      }

      final p = await Geolocator.getCurrentPosition(
        // Precisión baja
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return ResultadoUbicacion(
        EstadoUbicacion.disponible,
        PosicionUsuario(p.latitude, p.longitude, DateTime.now()),
      );
    } on TimeoutException {
      return const ResultadoUbicacion(EstadoUbicacion.error);
    } catch (_) {
      return const ResultadoUbicacion(EstadoUbicacion.error);
    }
  }

  @override
  Future<void> abrirAjustes() => Geolocator.openAppSettings();
}

/// Mensaje para el usuario según el estado
String textoEstadoUbicacion(EstadoUbicacion e) => switch (e) {
      EstadoUbicacion.desactivada => 'La ubicación está desactivada.',
      EstadoUbicacion.disponible => 'Ubicación activada.',
      EstadoUbicacion.permisoDenegado =>
        'Sin permiso de ubicación. Puedes volver a intentarlo cuando quieras.',
      EstadoUbicacion.permisoBloqueado =>
        'El permiso de ubicación está bloqueado. Actívalo en los ajustes del sistema.',
      EstadoUbicacion.servicioApagado =>
        'La ubicación del móvil está apagada. Enciéndela y vuelve a probar.',
      EstadoUbicacion.error =>
        'No se ha podido obtener tu ubicación. Prueba de nuevo en un sitio con mejor cobertura.',
    };

/// Distancia en km entre dos puntos sobre la superficie terrestre
double distanciaEntreKm(double lat1, double lon1, double lat2, double lon2) {
  const radioTierraKm = 6371.0088;
  double rad(double g) => g * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * radioTierraKm * math.asin(math.min(1.0, math.sqrt(a)));
}