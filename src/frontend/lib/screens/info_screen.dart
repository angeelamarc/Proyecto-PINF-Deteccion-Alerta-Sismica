// Información sobre el ROA y su red sísmica, con enlace a su web (RF-24).
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:frontend/resources/legal_text.dart';
import 'package:frontend/layout/content_card.dart';
import 'package:frontend/resources/theme/app_theme.dart';

class InfoPage extends StatelessWidget {
  const InfoPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Información')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          bloqueInfo(context, 'Real Observatorio de la Armada',
              'Institución científica de la Armada en San Fernando (Cádiz). Su Sección de Geofísica '
              'mantiene una red sísmica que registra la actividad del golfo de Cádiz, el Estrecho, '
              'el mar de Alborán y su entorno.'),
          bloqueInfo(context, 'Red sísmica',
              'Las estaciones del Observatorio se pueden ver en el mapa activando «Estaciones ROA».'),
          bloqueInfo(context, 'Más información', 'Consulta la web oficial del Real Observatorio de la Armada.'),
          FilledButton.icon(
            onPressed: () async {
              final uri = Uri.parse('https://armada.defensa.gob.es/');
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            },
            icon: const Icon(Icons.open_in_new),
            label: const Text('Abrir web oficial de la Armada'),
          ),
          bloqueInfo(context, 'Aviso legal', textoLegal),
        ]),
      );
}
