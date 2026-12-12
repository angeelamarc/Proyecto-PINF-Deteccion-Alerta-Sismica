// Descarga directa del servicio del ROA, sin backend de por medio.
//
// Guarda la última respuesta y su ETag en `SharedPreferences`: si el ROA
// contesta 304 se sirve la copia sin volver a descargar, y si falla la red se
// devuelve la copia marcando `desactualizado` (RD-06). Nunca consulta al ROA
// más de una vez cada 10 s aunque se fuerce la actualización.
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:frontend/resources/models/modelos.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Datos directamente del ROA, sin backend de por medio.
///
/// El backend solo hace falta para firmar los avisos de Firebase; los datos no
/// necesitan servidor. Esta clase pide `/api/ultimos` al ROA, guarda la última
/// respuesta en el móvil y la sirve cuando no hay red (RD-06).
class FuenteROADirecta {
  FuenteROADirecta({this.url = urlPorDefecto});

  static const String urlPorDefecto =
      'http://150.214.94.17:20000/api/ultimos?dias=7';

  /// Dirección del ROA. Es un campo para poder apuntarla a otro sitio en pruebas.
  final String url;

  /// RNF-09: el ROA pide como máximo una consulta por minuto.
  static const Duration minimoEntreConsultas = Duration(seconds: 60);

  static const String _claveCache = 'roa_cache';
  static const String _claveEtag = 'roa_etag';

  /// RD-06: los datos servidos no están frescos.
  bool desactualizado = false;

  /// Cuándo se consultó por última vez (para el freno de RNF-09).
  DateTime? ultimaConsulta;

  /// Devuelve los terremotos. [forzar] salta el freno de un minuto (deslizar la lista).
  Future<List<Terremoto>> obtener({bool forzar = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final ahora = DateTime.now();

    final espera = ultimaConsulta == null ? null : ahora.difference(ultimaConsulta!);
    if (!forzar && espera != null && espera < minimoEntreConsultas) {
      return _leerCache(prefs);
    }
    // Aunque se fuerce, no se machaca al ROA: como mucho una cada 10 segundos.
    if (forzar && espera != null && espera < const Duration(seconds: 10)) {
      return _leerCache(prefs);
    }

    try {
      // En web no se manda If-None-Match: el ROA no contesta al preflight
      // (OPTIONS), así que el navegador bloquearía cualquier cabecera propia.
      // En móvil no hay CORS y el ETag ahorra ancho de banda.
      final etag = kIsWeb ? null : prefs.getString(_claveEtag);
      final respuesta = await http.get(
        Uri.parse(url),
        headers: {if (etag != null) 'If-None-Match': etag},
      ).timeout(const Duration(seconds: 15));

      ultimaConsulta = ahora;

      // 304: no ha cambiado nada desde la última vez, sirve la copia guardada.
      if (respuesta.statusCode == 304) {
        desactualizado = false;
        return _leerCache(prefs);
      }
      if (respuesta.statusCode != 200) {
        throw Exception('El ROA respondió ${respuesta.statusCode}');
      }

      final texto = utf8.decode(respuesta.bodyBytes);
      final cuerpo = jsonDecode(texto) as Map<String, dynamic>;
      final eventos = cuerpo['eventos'] as List<dynamic>;

      await prefs.setString(_claveCache, texto);
      final nuevoEtag = respuesta.headers['etag'];
      if (nuevoEtag != null) await prefs.setString(_claveEtag, nuevoEtag);

      // El ROA marca sus propios datos como viejos cuando aún no ha podido
      // actualizarlos; eso también es "desactualizado" para nosotros.
      desactualizado = cuerpo['stale'] == true;
      return eventos
          .map((e) => Terremoto.desdeRoa(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      // Sin red (o el ROA no responde): se sirve la última copia y se avisa.
      desactualizado = true;
      ultimaConsulta = ahora;
      return _leerCache(prefs);
    }
  }

  Future<List<Terremoto>> _leerCache(SharedPreferences prefs) async {
    final guardado = prefs.getString(_claveCache);
    if (guardado == null) return [];
    final cuerpo = jsonDecode(guardado) as Map<String, dynamic>;
    final eventos = cuerpo['eventos'] as List<dynamic>;
    return eventos
        .map((e) => Terremoto.desdeRoa(e as Map<String, dynamic>))
        .toList();
  }

  /// Borra la copia local (botón de Ajustes).
  static Future<void> limpiarCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_claveCache);
    await prefs.remove(_claveEtag);
  }
}
