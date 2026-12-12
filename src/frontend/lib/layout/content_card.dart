// Tarjeta con título usada en las pantallas de contenido (consejos, glosario,
// información del ROA).
import 'package:flutter/material.dart';
import 'package:frontend/resources/theme/app_theme.dart';

Widget bloqueInfo(BuildContext c, String titulo, String texto) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: cardOf(c), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(titulo, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(texto, style: TextStyle(fontSize: 14, height: 1.4, color: mutedOf(c))),
      ]),
    );
