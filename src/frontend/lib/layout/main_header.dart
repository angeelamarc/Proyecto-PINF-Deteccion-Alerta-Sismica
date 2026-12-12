
// Cabecera de la portada: emblema del ROA, título y acceso al menú.
import 'package:flutter/material.dart';

class MainHeader extends StatelessWidget {
  final String periodo;
  final double magnitudMinima;
  final String zona;

  final ValueChanged<String> onPeriodoChanged;
  final ValueChanged<double?> onMagnitudChanged;
  final ValueChanged<String?> onZonaChanged;
  final VoidCallback onMenuTap;

  const MainHeader({
    super.key,
    required this.periodo,
    required this.magnitudMinima,
    required this.zona,
    required this.onPeriodoChanged,
    required this.onMagnitudChanged,
    required this.onZonaChanged,
    required this.onMenuTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF0B2545),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // CABECERA
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(
                  'assets/images/logo_armada.png',
                  width: 44,
                  height: 44,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return const SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(
                        Icons.image_not_supported,
                        color: Colors.white,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SISMO',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Real Observatorio de la Armada',
                      style: TextStyle(
                        color: Color(0xFFC7D4E8),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onMenuTap,
                icon: const Icon(
                  Icons.menu,
                  color: Colors.white,
                  size: 28,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // FILTRO POR PERIODO
          Row(
            children: [
              const Icon(
                Icons.filter_list,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _periodoChip('24 h'),
                    _periodoChip('7 días'),
                    _periodoChip('30 días'),
                    _periodoChip('Fechas'),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // FILTROS DE MAGNITUD Y ZONA
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<double>(
                  value: magnitudMinima,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Magnitud',
                    labelStyle: const TextStyle(
                      color: Color(0xFF0B2545),
                      fontSize: 12,
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 0.0,
                      child: Text('Todas'),
                    ),
                    DropdownMenuItem(
                      value: 2.0,
                      child: Text('≥ 2'),
                    ),
                    DropdownMenuItem(
                      value: 3.0,
                      child: Text('≥ 3'),
                    ),
                    DropdownMenuItem(
                      value: 4.0,
                      child: Text('≥ 4'),
                    ),
                  ],
                  onChanged: onMagnitudChanged,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: zona,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Zona',
                    labelStyle: const TextStyle(
                      color: Color(0xFF0B2545),
                      fontSize: 12,
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text('Toda la zona'),
                    ),
                    DropdownMenuItem(
                      value: 'cadiz',
                      child: Text('Golfo de Cádiz'),
                    ),
                    DropdownMenuItem(
                      value: 'estrecho',
                      child: Text('Estrecho y Alborán'),
                    ),
                    DropdownMenuItem(
                      value: 'andalucia',
                      child: Text('Andalucía'),
                    ),
                  ],
                  onChanged: onZonaChanged,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _periodoChip(String texto) {
    final seleccionado = periodo == texto;

    return GestureDetector(
      onTap: () => onPeriodoChanged(texto),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 7,
        ),
        decoration: BoxDecoration(
          color: seleccionado
              ? Colors.white
              : const Color(0xFF1D3B5C),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          texto,
          style: TextStyle(
            color: seleccionado
                ? const Color(0xFF0B2545)
                : Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
