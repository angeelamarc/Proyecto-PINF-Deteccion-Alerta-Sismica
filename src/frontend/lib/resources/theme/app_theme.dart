// Tema de la app: paleta azul/blanco tomada del Ministerio de Defensa (RF-28) y
// variantes clara y oscura (RNF-06). `mutedOf`, `cardOf` y compañía viven aquí
// para que las pantallas no repitan colores.
import 'package:flutter/material.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/domain/gestor_app.dart';

const navy = Color(0xFF0B2545);
const azul = Color(0xFF1D4ED8);

Color bgOf(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? const Color(0xFF0F172A)
    : const Color(0xFFF4F6F9);
Color cardOf(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? const Color(0xFF1E293B)
    : Colors.white;
Color mutedOf(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? const Color(0xFF94A3B8)
    : const Color(0xFF475569);

({Color bg, Color fg}) nivelMag(double m) => m < 3
    ? (bg: const Color(0xFFD1EBD8), fg: const Color(0xFF14532D))
    : m < 4
        ? (bg: const Color(0xFFFDE68A), fg: const Color(0xFF713F12))
        : m < 5
            ? (bg: const Color(0xFFFDBA74), fg: const Color(0xFF7C2D12))
            : (bg: const Color(0xFFB91C1C), fg: Colors.white);

String two(int n) => n.toString().padLeft(2, '0');

DateTime _ultimoDomingo(int y, int m) {
  var d = DateTime.utc(y, m + 1, 0);
  while (d.weekday != DateTime.sunday) {
    d = d.subtract(const Duration(days: 1));
  }
  return d;
}

DateTime aLocalEspana(DateTime utc) {
  final ini = _ultimoDomingo(utc.year, 3).add(const Duration(hours: 1));
  final fin = _ultimoDomingo(utc.year, 10).add(const Duration(hours: 1));
  final verano = !utc.isBefore(ini) && utc.isBefore(fin);
  return utc.add(Duration(hours: verano ? 2 : 1));
}

String fFecha(DateTime d) => '${two(d.day)}/${two(d.month)}/${d.year}';
String fHora(DateTime d) => '${two(d.hour)}:${two(d.minute)}';
DateTime vista(Terremoto q) => gestor.config.horaUTC ? q.utc : aLocalEspana(q.utc);
String sufijoHora() => gestor.config.horaUTC ? 'UTC' : 'hora local';
String fProf(double km) => gestor.config.millas
    ? '${(km * 0.621371).toStringAsFixed(1)} mi'
    : '${km.toStringAsFixed(1)} km';
String fDist(double km) => gestor.config.millas
    ? '${(km * 0.621371).round()} mi'
    : '${km.round()} km';
