// Acceso a los datos. Con `sinServidor` (por defecto) se descarga directo del
// ROA con `FuenteRoaDirecta`; si hay un backend configurado se pide a su
// `/terremotos`. Las estaciones y el cuestionario siguen simulados porque el
// ROA todavía no expone esos endpoints.
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:frontend/resources/data/fuente_roa_directa.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:http/http.dart' as http;

// Servicio REAL: habla con el backend FastAPI.
// Mantiene la misma "forma" que el mock (mismos métodos), así el resto
// de la app no necesita cambios.
class ServicioWebROA {
  bool sinConexion = false; // lo usa el interruptor "simular sin conexión" de Ajustes

  /// RD-06: el backend avisa de que sus datos no están al día.
  bool desactualizadoEnOrigen = false;

  /// Modo sin servidor: los datos se piden al ROA directamente desde el móvil.
  /// El backend solo se usaría para los avisos.
  bool sinServidor = false;

  final FuenteROADirecta _directa = FuenteROADirecta();

  /// Dirección elegida por el usuario en Ajustes. Manda sobre todo lo demás.
  static String? basePersonalizada;

  // Dirección del backend según dónde se ejecute la app.
  // Se puede fijar al compilar con:
  //   flutter build apk --dart-define=API_BASE=http://192.168.1.35:8000
  static const String _baseFijada = String.fromEnvironment('API_BASE');

  /// Dirección que se usa ahora mismo. Prioridad: Ajustes > compilación > plataforma.
  static String get baseUrl {
    final elegida = basePersonalizada;
    if (elegida != null && elegida.isNotEmpty) return elegida;
    if (_baseFijada.isNotEmpty) return _baseFijada;
    if (kIsWeb) return 'http://127.0.0.1:8000';        // navegador
    if (Platform.isAndroid) return 'http://10.0.2.2:8000'; // emulador Android
    return 'http://127.0.0.1:8000';                     // Windows, macOS, Linux, simulador iOS
  }

  /// Si la compilación trae una dirección de backend, la app arranca usándola
  /// en vez de ir directa al ROA.
  static bool get hayServidorFijado => _baseFijada.isNotEmpty;

  static String get _baseUrl => baseUrl;

  Future<List<Terremoto>> obtenerLista({bool forzar = false}) async {
    if (sinConexion) throw Exception('Sin conexión');

    if (sinServidor) {
      final lista = await _directa.obtener(forzar: forzar);
      desactualizadoEnOrigen = _directa.desactualizado;
      return lista;
    }

    final respuesta = await http
        .get(Uri.parse('$_baseUrl/terremotos'))
        .timeout(const Duration(seconds: 8));

    if (respuesta.statusCode != 200) {
      throw Exception('Error del servidor: ${respuesta.statusCode}');
    }

    final dynamic cuerpo = jsonDecode(utf8.decode(respuesta.bodyBytes));
    // El backend devuelve {generated, stale, n, eventos}. Se admite también la
    // lista pelada por si queda sirviendo una versión anterior.
    final List<dynamic> datos =
        cuerpo is List ? cuerpo : (cuerpo['eventos'] as List<dynamic>);
    desactualizadoEnOrigen = cuerpo is Map && cuerpo['stale'] == true;
    return datos
        .map((e) => Terremoto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // El backend todavía no tiene endpoint de estaciones: se mantienen fijas.
  Future<List<EstacionSismica>> obtenerEstaciones() async => const [
        EstacionSismica('SFS', 'San Fernando', 36.4667, -6.1986),
        EstacionSismica('EBR', 'Ebro', 41.1, 0.5),
        EstacionSismica('ALM', 'Almería', 36.8, -2.4),
        EstacionSismica('HUE', 'Huelva', 37.3, -6.9),
        EstacionSismica('CBR', 'Córdoba', 37.9, -4.8),
      ];

  // Tampoco hay endpoint para el cuestionario: sigue siendo simulado.
  Future<void> enviarRespuesta(RespuestaSentido r) async {
    await Future.delayed(const Duration(milliseconds: 500));
  }
}