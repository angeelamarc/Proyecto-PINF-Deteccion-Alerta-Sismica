// Portada: lista de terremotos con sus filtros (periodo, magnitud y zona),
// aviso de datos desactualizados (RD-06) y entrada a la ficha.
import 'package:flutter/material.dart';
import 'package:frontend/resources/legal_text.dart';
import 'package:frontend/resources/domain/gestor_app.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/theme/app_theme.dart';
import 'package:frontend/layout/common_widgets.dart';
import 'package:frontend/layout/menu_lateral.dart';
import 'package:frontend/resources/navigation.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _key = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    gestor.actualizar(); // RF-05: al abrir
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!gestor.legalAceptado) _mostrarAvisoLegal();
    });
  }

  void _mostrarAvisoLegal() => showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: const Text('Aviso legal'),
          content: const SingleChildScrollView(child: Text(textoLegal)),
          actions: [
            FilledButton(
                onPressed: () {
                  gestor.legalAceptado = true;
                  Navigator.pop(context);
                },
                child: const Text('Entendido y acepto')),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: gestor,
        builder: (context, _) {
          final lista = gestor.filtrados;
          return Scaffold(
            key: _key,
            drawer: const MenuLateral(),
            body: Column(children: [
              _cabecera(context),
              if (gestor.desactualizado) _bannerOffline(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(children: [
                  Expanded(
                      child: Text('${lista.length} seísmos · ${gestor.periodo.largo}',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600, color: mutedOf(context)))),
                  Icon(Icons.circle,
                      size: 8, color: gestor.desactualizado ? Colors.amber : const Color(0xFF16A34A)),
                  const SizedBox(width: 6),
                  Text(
                      gestor.cargando
                          ? 'Actualizando…'
                          : gestor.ultimaDescarga == null
                              ? 'Sin datos'
                              : 'Descarga ${fHora(gestor.ultimaDescarga!)}',
                      style: TextStyle(fontSize: 12, color: mutedOf(context))),
                ]),
              ),
              Expanded(
                child: Stack(children: [
                  RefreshIndicator(
                    onRefresh: () => gestor.actualizar(forzar: true), // RF-05: deslizar hacia abajo
                    child: lista.isEmpty
                        ? ListView(children: [
                            Padding(
                                padding: const EdgeInsets.all(48),
                                child: Center(
                                    child: Text(
                                        gestor.cargando
                                            ? 'Cargando terremotos…'
                                            : 'No hay terremotos con estos filtros.',
                                        style: TextStyle(color: mutedOf(context)))))
                          ])
                        : ListView.separated(
                            // El hueco de abajo deja sitio al pie y a la barra
                            // de navegación del sistema.
                            padding: EdgeInsets.fromLTRB(
                                12, 0, 12, 100 + huecoSistema(context)),
                            itemCount: lista.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (_, i) => _fila(lista[i]),
                          ),
                  ),
                  Positioned(
                      left: 16,
                      right: 16,
                      bottom: 20 + huecoSistema(context),
                      child: _pie(context)),
                ]),
              ),
            ]),
          );
        },
      );

  Widget _cabecera(BuildContext context) => Container(
        color: navy,
        padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 12, 16, 14),
        child: Column(children: [
          Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              alignment: Alignment.center,
              child: Image.asset('assets/images/logo_armada.png', fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Text('ROA', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 14)),),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('SISMO',
                    style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                Text('Real Observatorio de la Armada',
                    style: TextStyle(color: Color(0xFFC7D4E8), fontSize: 12)),
              ]),
            ),
            IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: Colors.white24, minimumSize: const Size(44, 44)),
              tooltip: 'Abrir menú',
              icon: const Icon(Icons.menu, color: Colors.white),
              onPressed: () => _key.currentState?.openDrawer(),
            ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            for (final p in Periodo.values) ...[
              Expanded(
                child: Semantics(
                  selected: gestor.periodo == p,
                  child: GestureDetector(
                    onTap: () => gestor.cambiar(() => gestor.periodo = p),
                    child: Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: gestor.periodo == p ? Colors.white : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white38),
                      ),
                      alignment: Alignment.center,
                      child: Text(p.corto,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: gestor.periodo == p ? FontWeight.w700 : FontWeight.w500,
                              color: gestor.periodo == p ? navy : Colors.white)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Badge(
              isLabelVisible: gestor.hayFiltroExtra,
              child: IconButton(
                tooltip: 'Más filtros',
                icon: const Icon(Icons.tune, color: Colors.white),
                onPressed: _filtros,
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            const Text('Hora:', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
            const Spacer(),
            for (final opcion in [false, true])
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => gestor.cambiar(() => gestor.config.horaUTC = opcion),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: gestor.config.horaUTC == opcion ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white38),
                    ),
                    child: Text(opcion ? 'UTC' : 'Local', style: TextStyle(
                      color: gestor.config.horaUTC == opcion ? navy : Colors.white,
                      fontSize: 12, fontWeight: FontWeight.w700,
                    )),
                  ),
                ),
              ),
          ]),
        ]),
      );

  Widget _bannerOffline() => Container(
        width: double.infinity,
        color: const Color(0xFFFEF3C7),
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          const Icon(Icons.cloud_off, color: Color(0xFF78350F), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'El servicio del ROA no responde. Se muestran los datos descargados'
              '${gestor.ultimaDescarga == null ? '' : ' el ${fFecha(gestor.ultimaDescarga!)} a las ${fHora(gestor.ultimaDescarga!)}'}'
              '; pueden no estar al día.',
              style: const TextStyle(color: Color(0xFF78350F), fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ]),
      );

  Widget _fila(Terremoto q) => Material(
        color: cardOf(context),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => abrirFicha(context, q),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              MagBadge(q.mag, q.tipo),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(q.zona,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text('Profundidad ${fProf(q.prof)}',
                      style: TextStyle(fontSize: 12, color: mutedOf(context))),
                  if (!q.revisado)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text('Provisional',
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFB45309))),
                    ),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(fFecha(vista(q)), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text('${fHora(vista(q))}${gestor.config.horaUTC ? ' UTC' : ''}',
                    style: TextStyle(fontSize: 12, color: mutedOf(context))),
              ]),
            ]),
          ),
        ),
      );

  Widget _pie(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
                color: cardOf(context),
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 3)]),
            child: Row(children: [
              for (final e in const [('<3', 1.0), ('3–4', 3.5), ('4–5', 4.5), ('5+', 5.5)])
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                      color: nivelMag(e.$2).bg, borderRadius: BorderRadius.circular(12)),
                  child: Text(e.$1,
                      style: TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w700, color: nivelMag(e.$2).fg)),
                ),
            ]),
          ),
          FloatingActionButton.extended(
            backgroundColor: azul,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.map_outlined),
            label: const Text('Mapa', style: TextStyle(fontWeight: FontWeight.w600)),
            onPressed: () =>
                Navigator.pushNamed(context, '/mapa'),
          ),
        ],
      );

  void _filtros() => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => ListenableBuilder(
          listenable: gestor,
          builder: (context, _) => Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 28 + huecoSistema(context)),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Filtros', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              Text('Magnitud mínima: ${gestor.magMin.toStringAsFixed(1)}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              Slider(
                value: gestor.magMin,
                min: 0,
                max: 5,
                divisions: 10,
                label: gestor.magMin.toStringAsFixed(1),
                onChanged: (v) => gestor.cambiar(() => gestor.magMin = v),
              ),
              const Text('Zona', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                ChoiceChip(
                    label: const Text('Todas'),
                    selected: gestor.zona == null,
                    onSelected: (_) => gestor.cambiar(() => gestor.zona = null)),
                for (final z in gestor.zonas)
                  ChoiceChip(
                      label: Text(z),
                      selected: gestor.zona == z,
                      onSelected: (_) => gestor.cambiar(() => gestor.zona = z)),
              ]),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                    onPressed: () => gestor.cambiar(() {
                          gestor.magMin = 0;
                          gestor.zona = null;
                        }),
                    child: const Text('Restablecer')),
              ),
            ]),
          ),
        ),
      );
}

// ---------- Mapa ----------
