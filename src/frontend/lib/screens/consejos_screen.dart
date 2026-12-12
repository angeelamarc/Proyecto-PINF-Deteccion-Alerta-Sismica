// Recomendaciones de actuación antes, durante y después de un sismo (RF-25).
import 'package:flutter/material.dart';
import 'package:frontend/layout/content_card.dart';

class ConsejosPage extends StatelessWidget {
  const ConsejosPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Consejos')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          bloqueInfo(context, 'Antes',
              '• Identifica los lugares seguros de cada estancia.\n• Fija a la pared muebles pesados y estanterías.\n'
              '• Prepara una mochila con linterna, agua, botiquín y documentos.\n• Acuerda un punto de reunión familiar.'),
          bloqueInfo(context, 'Durante',
              '• Mantén la calma. Agáchate, cúbrete bajo una mesa resistente y sujétate.\n'
              '• Aléjate de ventanas y objetos que puedan caer.\n• No uses el ascensor.\n• Si estás en la calle, aléjate de edificios y cables.'),
          bloqueInfo(context, 'Después',
              '• Comprueba si hay heridos y daños.\n• Revisa gas, agua y electricidad.\n'
              '• Ten presentes las réplicas.\n• Sigue las indicaciones de Protección Civil y llama al 112 solo en caso de emergencia.'),
        ]),
      );
}
