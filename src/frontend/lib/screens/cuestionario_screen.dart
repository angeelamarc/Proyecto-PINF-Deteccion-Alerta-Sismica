// Cuestionario «¿Lo has sentido?» (RF-21 a RF-23). Hoy el envío es simulado:
// el ROA todavía no ha facilitado la dirección de recepción.
import 'package:flutter/material.dart';
import 'package:frontend/resources/domain/gestor_app.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/theme/app_theme.dart';

// ---------- ¿Lo has sentido? ----------

class CuestionarioPage extends StatefulWidget {
  final Terremoto q;
  const CuestionarioPage(this.q, {super.key});
  @override
  State<CuestionarioPage> createState() => _CuestionarioPageState();
}

class _CuestionarioPageState extends State<CuestionarioPage> {
  static const grupos = [
    ('¿Dónde estabas?', ['En casa', 'En el trabajo', 'En la calle', 'En un vehículo']),
    ('¿Qué notaste?', ['Nada', 'Vibración leve', 'Objetos en movimiento', 'Me costó mantenerme en pie']),
    ('¿Viste algún daño?', ['Ninguno', 'Grietas pequeñas', 'Objetos caídos', 'Daños importantes']),
  ];
  final resp = <int, String>{};
  bool compartirUbi = false, enviado = false, enviando = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('¿Lo has sentido?')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Text('Tu respuesta ayuda a estimar cómo se percibió el seísmo. Son 3 preguntas. '
              'No se piden nombres ni datos de contacto.',
              style: TextStyle(fontSize: 13, color: mutedOf(context))),
          const SizedBox(height: 16),
          for (var i = 0; i < grupos.length; i++) ...[
            Text('${i + 1}. ${grupos[i].$1}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final o in grupos[i].$2)
                ChoiceChip(
                  label: Text(o),
                  selected: resp[i] == o,
                  onSelected: enviado ? null : (_) => setState(() => resp[i] = o),
                ),
            ]),
            const SizedBox(height: 20),
          ],
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Incluir mi ubicación aproximada'),
            subtitle: const Text('Opcional. Solo se envía si lo autorizas.'),
            value: compartirUbi,
            onChanged: enviado ? null : (v) => setState(() => compartirUbi = v),
          ),
          const SizedBox(height: 8),
          if (!enviado)
            SizedBox(
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: navy, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                onPressed: resp.length < 3 || enviando
                    ? null
                    : () async {
                        setState(() => enviando = true);
                        await gestor.enviarRespuesta(RespuestaSentido(
                            resp[1] != 'Nada',
                            compartirUbi ? 'ubicación aproximada' : 'no compartida',
                            resp[1]!,
                            resp[2]!));
                        if (mounted) setState(() => enviado = true);
                      },
                child: Text(enviando ? 'Enviando…' : 'Simular envío de respuesta'),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(12)),
              child: const Row(children: [
                Icon(Icons.check, color: Color(0xFF14532D)),
                SizedBox(width: 12),
                Expanded(
                    child: Text('Respuesta simulada. No se ha enviado al servicio del ROA en esta versión.',
                        style: TextStyle(color: Color(0xFF14532D), fontWeight: FontWeight.w600))),
              ]),
            ),
        ]),
      );
}

// ---------- Menú lateral e informativas ----------
