// Glosario de términos sísmicos (RF-26).
import 'package:flutter/material.dart';
import 'package:frontend/layout/content_card.dart';

class GlosarioPage extends StatelessWidget {
  const GlosarioPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Glosario')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          bloqueInfo(context, 'Magnitud', 'Medida de la energía liberada por el terremoto. Un solo valor por evento.'),
          bloqueInfo(context, 'Intensidad', 'Efectos observados en un lugar concreto; varía según la distancia y el terreno.'),
          bloqueInfo(context, 'Epicentro', 'Punto de la superficie situado sobre el lugar donde se origina la rotura.'),
          bloqueInfo(context, 'Profundidad', 'Distancia entre la superficie y el punto donde se origina el terremoto.'),
          bloqueInfo(context, 'Tipo de magnitud (mbLg, Mw…)', 'Método usado para calcularla. Distintos métodos pueden dar valores algo distintos.'),
        ]),
      );
}
