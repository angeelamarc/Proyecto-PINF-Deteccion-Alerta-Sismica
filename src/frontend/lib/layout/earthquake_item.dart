// Fila de un terremoto en la lista: magnitud, zona, fecha y estado.
import 'package:flutter/material.dart';

class EarthquakeItem extends StatelessWidget {
  final double magnitud;
  final String tipo;
  final String zona;
  final int profundidad;
  final String fecha;
  final String hora;
  final bool revisado;

  const EarthquakeItem({
    super.key,
    required this.magnitud,
    required this.tipo,
    required this.zona,
    required this.profundidad,
    required this.fecha,
    required this.hora,
    required this.revisado,
  });

  Color get colorMagnitud {
    if (magnitud < 3) {
      return const Color(0xFFDCFCE7);
    } else if (magnitud < 4) {
      return const Color(0xFFFEF3C7);
    } else if (magnitud < 5) {
      return const Color(0xFFFED7AA);
    } else {
      return const Color(0xFFFECACA);
    }
  }

  Color get colorTexto {
    if (magnitud < 3) {
      return const Color(0xFF166534);
    } else if (magnitud < 4) {
      return const Color(0xFF92400E);
    } else if (magnitud < 5) {
      return const Color(0xFF9A3412);
    } else {
      return const Color(0xFF991B1B);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: revisado
            ? null
            : Border.all(
                color: const Color(0xFF64748B),
                width: 1.5,
                style: BorderStyle.solid,
              ),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: colorMagnitud,
              borderRadius: BorderRadius.circular(12),
              border: revisado
                  ? null
                  : Border.all(
                      color: colorTexto,
                      width: 1.5,
                      style: BorderStyle.solid,
                    ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  magnitud.toStringAsFixed(1),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: colorTexto,
                  ),
                ),
                Text(
                  tipo,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: colorTexto,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  zona,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0F172A),
                  ),
                ),

                const SizedBox(height: 4),

                Row(
                  children: [
                    Text(
                      'Prof. ${profundidad.toStringAsFixed(1)} km',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF475569),
                      ),
                    ),

                    if (!revisado) ...[
                      const SizedBox(width: 6),
                      const Text(
                        'Provisional',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                fecha,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                hora,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF475569),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
