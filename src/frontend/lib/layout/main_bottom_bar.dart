// Barra de navegación inferior (lista / mapa / ajustes).
import 'package:flutter/material.dart';

class MainBottomBar extends StatelessWidget {
  final VoidCallback onMapTap;

  const MainBottomBar({
    super.key,
    required this.onMapTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0x00F4F6F9),
            Color(0xFFF4F6F9),
          ],
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.12),
                  blurRadius: 4,
                ),
              ],
            ),
            child: const Row(
              children: [
                _MagnitudeLabel(
                  texto: '<3',
                  color: Color(0xFFDCFCE7),
                  textoColor: Color(0xFF166534),
                ),
                _MagnitudeLabel(
                  texto: '3–4',
                  color: Color(0xFFFEF3C7),
                  textoColor: Color(0xFF92400E),
                ),
                _MagnitudeLabel(
                  texto: '4–5',
                  color: Color(0xFFFED7AA),
                  textoColor: Color(0xFF9A3412),
                ),
                _MagnitudeLabel(
                  texto: '5+',
                  color: Color(0xFFFECACA),
                  textoColor: Color(0xFF991B1B),
                ),
              ],
            ),
          ),

          ElevatedButton.icon(
            onPressed: onMapTap,
            icon: const Icon(Icons.map_outlined),
            label: const Text('Mapa'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1D4ED8),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 15,
              ),
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MagnitudeLabel extends StatelessWidget {
  final String texto;
  final Color color;
  final Color textoColor;

  const _MagnitudeLabel({
    required this.texto,
    required this.color,
    required this.textoColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: textoColor,
        ),
      ),
    );
  }
}
