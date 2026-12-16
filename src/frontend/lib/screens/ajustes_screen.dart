// Ajustes: tema, umbral de magnitud de los avisos, servidor, borrado de caché
// y texto legal. Cada cambio se aplica al `gestor` y reajusta la suscripción.
import 'package:flutter/material.dart';
import 'package:frontend/resources/domain/gestor_app.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/location/servicio_ubicacion.dart';
import 'package:frontend/resources/theme/app_theme.dart';
import 'package:frontend/screens/info_screen.dart';

// ---------- Ajustes ----------

class AjustesPage extends StatelessWidget {
  const AjustesPage({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: gestor,
        builder: (context, _) {
          final c = gestor.config;
          Widget grupo(String t, List<Widget> hijos) => Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(color: cardOf(context), borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text(t.toUpperCase(),
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: .6, color: mutedOf(context)))),
                  ...hijos,
                ]),
              );
          return Scaffold(
            appBar: AppBar(title: const Text('Ajustes')),
            body: ListView(padding: const EdgeInsets.all(16), children: [
              grupo('Avisos', [
                SwitchListTile(
                    title: const Text('Recibir avisos'),
                    subtitle: Text(gestor.avisos.activo
                        ? 'Suscrito: ${gestor.avisos.suscritos.isEmpty ? "ninguno" : gestor.avisos.suscritos.join(", ")}'
                        : gestor.avisos.estado),
                    value: c.avisos,
                    onChanged: (v) => gestor.cambiar(() => c.avisos = v)),
                SwitchListTile(
                    title: const Text('Con sonido'),
                    value: c.sonido,
                    onChanged: c.avisos ? (v) => gestor.cambiar(() => c.sonido = v) : null),
                ListTile(
                    title: Text('Avisar de seísmos de magnitud ≥ '
                        '${c.magAvisos.clamp(1.0, 3.0).toStringAsFixed(1)}'),
                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Slider(
                          value: c.magAvisos.clamp(1.0, 3.0),
                          min: 1,
                          max: 3,
                          divisions: 2,
                          label: c.magAvisos.clamp(1.0, 3.0).toStringAsFixed(1),
                          onChanged: c.avisos ? (v) => gestor.cambiar(() => c.magAvisos = v) : null),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                            'Comunica tres niveles fijos (≥1, ≥2 y ≥3): no hay avisos '
                            'más finos que eso.',
                            style: TextStyle(fontSize: 12, color: mutedOf(context))),
                      ),
                    ])),
                const SizedBox(height: 8),
              ]),
              grupo('Zona', [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: DropdownButtonFormField<String>(
                    // Si la zona elegida ya no aparece en los datos (el ROA
                    // publica nombres libres), el desplegable se queda en
                    // "Todas" en vez de romper por un valor que no está en la
                    // lista.
                    value: gestor.zonas.contains(gestor.zona) ? gestor.zona : null,
                    decoration: const InputDecoration(
                        labelText: 'Filtrar la lista por zona', border: OutlineInputBorder()),
                    items: [
                      const DropdownMenuItem<String>(
                          value: null, child: Text('Todas las zonas')),
                      for (final z in gestor.zonas)
                        DropdownMenuItem<String>(value: z, child: Text(z)),
                    ],
                    onChanged: (v) => gestor.cambiar(() => gestor.zona = v),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                      'Los nombres salen del propio ROA, no de una lista fija. '
                      'Filtra lo que se ve en la lista; los avisos siguen llegando '
                      'de cualquier zona.',
                      style: TextStyle(fontSize: 12, color: mutedOf(context))),
                ),
              ]),
              grupo('Formato', [
                SwitchListTile(
                    title: const Text('Mostrar horas en UTC'),
                    subtitle: const Text('Por defecto, hora local de España'),
                    value: c.horaUTC,
                    onChanged: (v) => gestor.cambiar(() => c.horaUTC = v)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Kilómetros')),
                      ButtonSegment(value: true, label: Text('Millas')),
                    ],
                    selected: {c.millas},
                    onSelectionChanged: (s) => gestor.cambiar(() => c.millas = s.first),
                  ),
                ),
              ]),
              grupo('Apariencia', [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: SegmentedButton<TemaPreferido>(
                    segments: const [
                      ButtonSegment(value: TemaPreferido.sistema, label: Text('Sistema')),
                      ButtonSegment(value: TemaPreferido.claro, label: Text('Claro')),
                      ButtonSegment(value: TemaPreferido.oscuro, label: Text('Oscuro')),
                    ],
                    selected: {c.tema},
                    onSelectionChanged: (s) => gestor.cambiar(() => c.tema = s.first),
                  ),
                ),
              ]),
              grupo('Privacidad', [
                SwitchListTile(
                    title: const Text('Usar mi ubicación'),
                    subtitle: Text(c.ubicacion
                        ? 'Se usa solo en tu móvil para marcarte en el mapa y calcular distancias. No se envía.'
                        : 'Para ver a qué distancia ha sido cada terremoto y dónde estás en el mapa.'),
                    value: c.ubicacion,
                    onChanged: (v) async {
                      if (!v) {
                        gestor.desactivarUbicacion();
                        return;
                      }
                      final mensajes = ScaffoldMessenger.of(context);
                      final estado = await gestor.activarUbicacion();
                      if (estado != EstadoUbicacion.disponible) {
                        mensajes.showSnackBar(SnackBar(
                          content: Text(textoEstadoUbicacion(estado)),
                          action: estado == EstadoUbicacion.permisoBloqueado
                              ? SnackBarAction(
                                  label: 'Ajustes',
                                  onPressed: gestor.proveedorUbicacion.abrirAjustes)
                              : null,
                        ));
                      }
                    }),
                ListTile(
                  title: const Text('Aviso legal'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const InfoPage())),
                ),
              ]),
              grupo('Servidor', [
                SwitchListTile(
                    title: const Text('Datos directos del ROA'),
                    subtitle: const Text('Sin backend: la app consulta el ROA y guarda '
                        'una copia local. El servidor quedaría solo para los avisos.'),
                    value: gestor.sinServidor,
                    onChanged: (v) => gestor.cambiarModoServidor(v)),
                if (!gestor.sinServidor) const _CampoServidor(),
              ]),
              grupo('Demostración', [
                SwitchListTile(
                    title: const Text('Simular servicio sin conexión'),
                    subtitle: const Text('Desliza la lista para ver el aviso de datos desactualizados'),
                    value: gestor.simularSinConexion,
                    onChanged: (v) => gestor.cambiar(() => gestor.simularSinConexion = v)),
              ]),
            ]),
          );
        },
      );
}

/// Campo para cambiar la dirección del backend sin recompilar la app.
class _CampoServidor extends StatefulWidget {
  const _CampoServidor();

  @override
  State<_CampoServidor> createState() => _CampoServidorState();
}

class _CampoServidorState extends State<_CampoServidor> {
  late final TextEditingController _texto = TextEditingController(text: gestor.servidor);
  bool _probando = false;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    setState(() => _probando = true);
    final error = await gestor.cambiarServidor(_texto.text);
    if (!mounted) return;
    setState(() => _probando = false);

    final mensaje = error ??
        (gestor.desactualizado
            ? 'No responde: ${gestor.servidor}'
            : 'Conectado · ${gestor.total} terremotos');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mensaje)));
    _texto.text = gestor.servidor;
  }

  Future<void> _restablecer() async {
    await gestor.restaurarServidor();
    if (!mounted) return;
    _texto.text = gestor.servidor;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Dirección restablecida: ${gestor.servidor}')));
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Dirección del servicio de datos',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('Todos los móviles que usen la app deben apuntar aquí.',
              style: TextStyle(fontSize: 12, color: mutedOf(context))),
          const SizedBox(height: 10),
          TextField(
            controller: _texto,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(
              isDense: true,
              border: OutlineInputBorder(),
              hintText: 'https://mi-servidor.ejemplo.com',
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            FilledButton(
              onPressed: _probando ? null : _guardar,
              child: Text(_probando ? 'Probando…' : 'Guardar y probar'),
            ),
            const SizedBox(width: 8),
            TextButton(
                onPressed: _probando ? null : _restablecer, child: const Text('Restablecer')),
          ]),
        ]),
      );
}
