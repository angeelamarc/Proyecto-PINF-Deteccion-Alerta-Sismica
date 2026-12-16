// Menú lateral desplegable (Drawer) con sus opciones.
import 'package:flutter/material.dart';
import 'package:frontend/resources/theme/app_theme.dart';
import 'package:frontend/layout/common_widgets.dart';
import 'package:frontend/resources/legal_text.dart';
import 'package:frontend/screens/info_screen.dart';
import 'package:frontend/screens/consejos_screen.dart';
import 'package:frontend/screens/glosario_screen.dart';
import 'package:frontend/screens/ajustes_screen.dart';

class MenuLateral extends StatelessWidget {
  const MenuLateral({super.key});

  @override
  Widget build(BuildContext context) {
    void ir(Widget w) {
      Navigator.pop(context);
      Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    }

    Widget item(IconData i, Color bg, Color fg, String t, String s, Widget page) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: cardOf(context),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => ir(page),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
                      child: Icon(i, color: fg)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                      Text(s, style: TextStyle(fontSize: 12, color: mutedOf(context))),
                    ]),
                  ),
                  Icon(Icons.chevron_right, color: mutedOf(context)),
                ]),
              ),
            ),
          ),
        );

    return Drawer(
      backgroundColor: bgOf(context),
      shape: const RoundedRectangleBorder(),
      child: Column(children: [
        Container(
          width: double.infinity,
          color: navy,
          padding: EdgeInsets.fromLTRB(
              16, MediaQuery.of(context).padding.top + 16, 16, 24 + huecoSistema(context)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                  tooltip: 'Cerrar menú',
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context)),
            ),
            Row(children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                alignment: Alignment.center,
                child: Image.asset('assets/images/logo_armada.png', fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Text('ROA', style: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800))),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Real Observatorio de la Armada',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                  SizedBox(height: 4),
                  Text('Sección de Geofísica · San Fernando',
                      style: TextStyle(color: Color(0xFFC7D4E8), fontSize: 13)),
                ]),
              ),
            ]),
          ]),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(12), children: [
            item(Icons.info_outline, const Color(0xFFDBEAFE), azul, 'Información',
                'Observatorio, red sísmica y aviso legal', const InfoPage()),
            item(Icons.shield_outlined, const Color(0xFFDCFCE7), const Color(0xFF15803D), 'Consejos',
                'Qué hacer antes, durante y después', const ConsejosPage()),
            item(Icons.menu_book_outlined, const Color(0xFFFEF3C7), const Color(0xFF92400E), 'Glosario',
                'Magnitud, intensidad, epicentro…', const GlosarioPage()),
            item(Icons.settings_outlined, const Color(0xFFE2E8F0), const Color(0xFF334155), 'Ajustes',
                'Avisos, unidades, hora y tema', const AjustesPage()),
            item(Icons.lock_outline, const Color(0xFFE2E8F0), const Color(0xFF334155), 'Política de privacidad', 'Qué datos usamos y cuáles no', const PrivacidadPage()),
            item(Icons.description_outlined, const Color(0xFFE2E8F0), const Color(0xFF334155), 'Aviso legal', 'Datos informativos y provisionales', const AvisoLegalPage()),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Datos sísmicos: Real Observatorio de la Armada\nVersión 1.0',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: mutedOf(context))),
        ),
      ]),
    );
  }
}

class PrivacidadPage extends StatelessWidget {
 const PrivacidadPage({super.key});
 @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Política de privacidad')), body: ListView(padding: const EdgeInsets.all(16), children: [Text('Esta versión de demostración utiliza datos sísmicos simulados y no transmite información personal. La ubicación del dispositivo es opcional: solo se pide si tú la activas, se usa dentro del móvil para marcarte en el mapa y calcular distancias, no se guarda ni se envía. El cuestionario tampoco envía respuestas al ROA en esta versión.', style: TextStyle(fontSize: 14, height: 1.5, color: mutedOf(context))), const SizedBox(height: 12), const Text('En la versión final, la ubicación solo se enviará junto a una respuesta «¿Lo has sentido?» cuando el usuario lo autorice expresamente.') ]));
}

class AvisoLegalPage extends StatelessWidget {
 const AvisoLegalPage({super.key});
 @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Aviso legal')), body: ListView(padding: const EdgeInsets.all(16), children: [Text(textoLegal, style: TextStyle(fontSize: 14, height: 1.5, color: mutedOf(context)))]));
}
