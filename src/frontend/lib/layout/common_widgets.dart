// Piezas compartidas por las pantallas: `MagBadge` (magnitud con su escala de
// color), chips de estado, y helpers de color y de hueco para la barra del
// sistema (`huecoSistema`).
import 'package:flutter/material.dart';
import 'package:frontend/resources/theme/app_theme.dart';

class MagBadge extends StatelessWidget {
  final double mag;
  final String tipo;
  final double size;
  const MagBadge(this.mag, this.tipo, {super.key, this.size = 56});
  @override
  Widget build(BuildContext context) {
    final n = nivelMag(mag);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: n.bg, borderRadius: BorderRadius.circular(size * .2)),
      alignment: Alignment.center,
      // FittedBox: con fuentes grandes (o la fuente de los tests) el número y
      // el tipo no caben en el cuadro y desbordaban. Así se escalan.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(mag.toStringAsFixed(1),
            style: TextStyle(
                color: n.fg, fontSize: size * .36, fontWeight: FontWeight.w800, height: 1.1)),
        Text(tipo, style: TextStyle(color: n.fg, fontSize: size * .18, fontWeight: FontWeight.w600)),
      ]),
      ),
    );
  }
}

class EstadoChip extends StatelessWidget {
  final bool revisado;
  const EstadoChip(this.revisado, {super.key});
  @override
  Widget build(BuildContext context) {
    final bg = revisado ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7);
    final fg = revisado ? const Color(0xFF14532D) : const Color(0xFF78350F);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(revisado ? Icons.check : Icons.schedule, size: 14, color: fg),
        const SizedBox(width: 6),
        Text(revisado ? 'Localización revisada' : 'Provisional · automática',
            style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// Hueco que ocupa la barra de navegación del sistema en la parte de abajo.
///
/// Con los tres botones de Android son ~48 px lógicos; con la barra de gestos,
/// ~24; en web y escritorio, 0. Si un botón o un pie se coloca a una distancia
/// fija del borde, queda justo debajo de esa barra y no se puede pulsar: hay
/// que sumarle este valor (`bottom: 20 + huecoSistema(context)`).
double huecoSistema(BuildContext context) =>
    MediaQuery.viewPaddingOf(context).bottom;
