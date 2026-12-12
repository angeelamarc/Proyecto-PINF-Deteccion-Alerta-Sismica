// Ficha del terremoto: datos, estado de revisión (RF-14/RS-03), vista previa
// del epicentro, compartir (RF-15) y acceso al cuestionario «¿Lo has sentido?».
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:frontend/resources/domain/gestor_app.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/theme/app_theme.dart';
import 'package:frontend/layout/common_widgets.dart';
import 'package:frontend/layout/map_painter.dart';
import 'package:frontend/screens/cuestionario_screen.dart';

class FichaPage extends StatelessWidget {
  final Terremoto q;
  const FichaPage(this.q, {super.key});

  String get _texto =>
      'Terremoto de magnitud ${q.mag.toStringAsFixed(1)} (${q.tipo}) en ${q.zona}, '
      '${fFecha(aLocalEspana(q.utc))} ${fHora(aLocalEspana(q.utc))} hora local. '
      'Prof. ${q.prof.toStringAsFixed(1)} km. ${q.revisado ? 'Localización revisada.' : 'Localización provisional.'} '
      'Fuente: Real Observatorio de la Armada.';

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final dist = gestor.distanciaKm(q);
    final loc = aLocalEspana(q.utc);
    final datos = <(String, String)>[
      ('Fecha', fFecha(loc)),
      ('Hora (local / UTC)', '${fHora(loc)} / ${fHora(q.utc)}'),
      ('Latitud', '${q.lat.abs().toStringAsFixed(4)}° ${q.lat >= 0 ? 'N' : 'S'}'),
      ('Longitud', '${q.lon.abs().toStringAsFixed(4)}° ${q.lon >= 0 ? 'E' : 'O'}'),
      ('Profundidad', fProf(q.prof)),
      ('Tipo de magnitud', q.tipo),
      ('Zona', q.zona),
      ('Estado', q.revisado ? 'Revisada' : 'Provisional'),
    ];
    Future<void> compartir() async {
      await SharePlus.instance.share(ShareParams(text: _texto));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Ficha del terremoto'), actions: [
        IconButton(tooltip: 'Compartir', icon: const Icon(Icons.share_outlined), onPressed: compartir),
      ]),
      body: ListView(
          padding: EdgeInsets.fromLTRB(16, 20, 16, 32 + huecoSistema(context)),
          children: [
        Row(children: [
          MagBadge(q.mag, q.tipo, size: 84),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(q.zona, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.2)),
              const SizedBox(height: 6),
              Text('${fFecha(vista(q))} · ${fHora(vista(q))} ${sufijoHora()}',
                  style: TextStyle(fontSize: 14, color: mutedOf(context))),
              const SizedBox(height: 8),
              EstadoChip(q.revisado),
            ]),
          ),
        ]),
        if (!q.revisado)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
                'Localización automática: puede cambiar cuando un sismólogo del ROA la revise.',
                style: TextStyle(fontSize: 12.5, color: mutedOf(context))),
          ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 200,
            child: Stack(children: [
              Positioned.fill(
                child: Semantics(
                  label: 'Mapa centrado en el epicentro',
                  child: CustomPaint(
                      painter: MapaPainter([q], const [], false, dark, focus: posicionMapa(q.lat, q.lon))),
                ),
              ),
              Positioned(
                right: 10,
                bottom: 10,
                child: ActionChip(
                  backgroundColor: cardOf(context),
                  avatar: const Icon(Icons.open_in_full, size: 16),
                  label: const Text('Ampliar mapa'),
                  onPressed: () => Navigator.pushNamed(context, '/mapa'),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        if (dist != null)
          _caja(context,
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: const Color(0xFFDBEAFE), borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.place_outlined, color: azul),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('A ${fDist(dist)} de tu ubicación',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text('Calculado en tu móvil; tu ubicación no se envía',
                        style: TextStyle(fontSize: 12, color: mutedOf(context))),
                  ]),
                ),
              ])),
        if (dist != null) const SizedBox(height: 12),
        _caja(context,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('DATOS DEL EVENTO',
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: .6, color: mutedOf(context))),
              const SizedBox(height: 8),
              Wrap(children: [
                for (final d in datos)
                  FractionallySizedBox(
                    widthFactor: .5,
                    child: _dato(context, d.$1, d.$2),
                  ),
              ]),
              _dato(context, 'Identificador del evento', q.id, mono: true),
            ])),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: SizedBox(
              height: 52,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                onPressed: compartir,
                icon: const Icon(Icons.ios_share, size: 18),
                label: const Text('Compartir'),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 52,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: azul, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                onPressed: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => CuestionarioPage(q))),
                icon: const Icon(Icons.vibration, size: 18),
                label: const Text('¿Lo has sentido?'),
              ),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _caja(BuildContext c, {required Widget child}) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: cardOf(c), borderRadius: BorderRadius.circular(16)),
      child: child);

  Widget _dato(BuildContext c, String k, String v, {bool mono = false}) => Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: mutedOf(c).withAlpha(40)))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(k, style: TextStyle(fontSize: 12, color: mutedOf(c))),
          const SizedBox(height: 4),
          Text(v,
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600, fontFamily: mono ? 'monospace' : null)),
        ]),
      );
}
