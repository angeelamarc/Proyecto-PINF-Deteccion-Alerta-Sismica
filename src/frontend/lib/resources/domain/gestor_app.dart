// Estado global de la app (`ChangeNotifier`): datos descargados, filtros de la
// lista, ajustes del usuario y suscripción a los avisos. Las pantallas escuchan
// esta única instancia (`gestor`) en lugar de pasarse los datos entre ellas.
import 'package:flutter/material.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/data/servicio_web_roa.dart';
import 'package:frontend/resources/notifications/servicio_avisos.dart';
import 'package:frontend/resources/location/servicio_ubicacion.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/widgets.dart';

class GestorApp extends ChangeNotifier {
  final ServicioWebROA _servicio = ServicioWebROA();

  final ConfigUsuario config = ConfigUsuario();

  /// Suscripción a los topics de avisos (FCM).
  final ServicioAvisos avisos = ServicioAvisos();
  /// Quien obtiene la ubicación del móvil. No es `final` para que las pruebas
  /// puedan poner uno falso.
  ProveedorUbicacion proveedorUbicacion = ProveedorGeolocator();

  /// Última posición del usuario, solo en memoria: no se guarda en
  /// disco ni se envía. Es `null` si no la ha activado.
  PosicionUsuario? posicionUsuario;
  
  EstadoUbicacion estadoUbicacion = EstadoUbicacion.desactivada;

  List<Terremoto> _cache = [];
  List<EstacionSismica> estaciones = [];

  DateTime? ultimaDescarga;

  bool cargando = false;
  bool desactualizado = false;
  bool legalAceptado = false;
  bool simularSinConexion = false;

  /// Datos directos del ROA, sin backend (el backend solo queda para los avisos).
  bool sinServidor = true; // por defecto la app no depende de ningún servidor

  Periodo periodo = Periodo.dia;
  double magMin = 0;
  String? zona;

  List<String> get zonas =>
      (_cache.map((q) => q.zona).toSet().toList()..sort());

  List<Terremoto> get filtrados => filtradosCon(periodo);

  /// Los mismos filtros pero con otro periodo, para las vistas que tienen su
  /// propio selector de fechas (el mapa).
  List<Terremoto> filtradosCon(Periodo p) {
    final ahora = DateTime.now().toUtc();

    final l = _cache
        .where((q) =>
            ahora.difference(q.utc).inHours < p.dias * 24 &&
            q.mag >= magMin &&
            (zona == null || q.zona == zona))
        .toList()
      ..sort((a, b) => b.utc.compareTo(a.utc));

    return l;
  }

  bool get hayFiltroExtra => magMin > 0 || zona != null;

  Future<void> actualizar({bool forzar = false}) async {
    if (cargando) return;

    cargando = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });

    try {
      _servicio.sinConexion = simularSinConexion;
      _servicio.sinServidor = sinServidor;

      _cache = await _servicio.obtenerLista(forzar: forzar);
      estaciones = await _servicio.obtenerEstaciones();

      ultimaDescarga = DateTime.now();
      // RD-06: si el backend avisa de que sus datos no están al día, se muestra
      // igual que cuando no hay conexión.
      desactualizado = _servicio.desactualizadoEnOrigen;
    } catch (_) {
      desactualizado = true;
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  void cambiar(VoidCallback f) {
    f();
    notifyListeners();
    // Cada cambio de ajustes recalcula la suscripción: si el usuario apaga los
    // avisos o sube la magnitud mínima, se da de baja de los topics que sobran.
    avisos.aplicar(config);
  }

  /// Arranca Firebase y deja el dispositivo suscrito según los ajustes.
  Future<void> iniciarAvisos() => avisos.iniciar(config);

  // ---------- dirección del servidor ----------

  static const _claveServidor = 'servidor';
  static const _claveSinServidor = 'sinServidor';

  /// Total de terremotos descargados, sin filtros.
  int get total => _cache.length;

  /// Dirección del backend que se está usando.
  String get servidor => ServicioWebROA.baseUrl;

  /// Recupera la dirección guardada en Ajustes (si la hay).
  Future<void> cargarPreferencias() async {
    final prefs = await SharedPreferences.getInstance();
    final guardada = prefs.getString(_claveServidor);
    if (guardada != null && guardada.isNotEmpty) {
      ServicioWebROA.basePersonalizada = guardada;
    }
    sinServidor = prefs.getBool(_claveSinServidor) ??
        !ServicioWebROA.hayServidorFijado; // con API_BASE se arranca en modo servidor
  }

  /// Activa o desactiva el modo sin servidor (datos directos del ROA).
  Future<void> cambiarModoServidor(bool directo) async {
    sinServidor = directo;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_claveSinServidor, directo);
    notifyListeners();
    await actualizar(forzar: true);
  }

  /// Cambia el servidor, lo guarda y recarga. Devuelve el error, o null si fue bien.
  Future<String?> cambiarServidor(String direccion) async {
    final limpia = direccion.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(limpia);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      return 'Dirección no válida. Ejemplo: https://mi-servidor.ejemplo.com';
    }

    ServicioWebROA.basePersonalizada = limpia;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_claveServidor, limpia);
    await actualizar();
    notifyListeners();
    return null;
  }

  /// Vuelve a la dirección de fábrica (la que trae la compilación).
  Future<void> restaurarServidor() async {
    ServicioWebROA.basePersonalizada = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_claveServidor);
    await actualizar();
    notifyListeners();
  }

  Future<void> enviarRespuesta(RespuestaSentido r) =>
      _servicio.enviarRespuesta(r);


  /// Pide la ubicacion solo cuando el usuario lo pide
  /// Si sale bien, activa el ajuste y guarda la posicion
  Future<EstadoUbicacion> activarUbicacion() async {
    final r = await proveedorUbicacion.obtener();
    estadoUbicacion = r.estado;
    if (r.estado == EstadoUbicacion.disponible) {
      posicionUsuario = r.posicion;
      config.ubicacion = true;
    } else {
      posicionUsuario = null;
      config.ubicacion = false;
    }
    notifyListeners();
    return r.estado;
  }

  /// Apaga la ubicación y **olvida** la posición.
  void desactivarUbicacion() {
    posicionUsuario = null;
    estadoUbicacion = EstadoUbicacion.desactivada;
    config.ubicacion = false;
    notifyListeners();
  }

  /// Distancia en km del usuario al epicentro o `null` si no ha dado la
  /// ubicación (entonces la ficha simplemente no enseña la distancia).
  double? distanciaKm(Terremoto q) {
    final p = posicionUsuario;
    if (!config.ubicacion || p == null) return null;
    return distanciaEntreKm(p.lat, p.lon, q.lat, q.lon);
  }
}

final gestor = GestorApp();
