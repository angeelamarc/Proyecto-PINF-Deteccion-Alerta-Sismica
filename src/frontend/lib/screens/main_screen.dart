// Contenedor principal: cabecera, contenido de cada pestaña y barra inferior.
import 'package:flutter/material.dart';
import 'package:frontend/layout/main_header.dart';
import 'package:frontend/layout/main_bottom_bar.dart';
import 'package:frontend/layout/earthquake_item.dart';

import 'menu.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  String periodo = '24 h';
  double magnitudMinima = 0;
  String zona = 'all';
  bool horaLocal = true;

  // Datos de ejemplo
  final List<Map<String, dynamic>> terremotos = [
    {
      'mag': 4.5,
      'type': 'mbLg',
      'zone': 'Mediterráneo-Baleares',
      'reg': 'resto',
      'depth': 0,
      'date': '10/11/2026',
      'time': '10:31',
      'age': 0,
      'rev': true,
    },
    {
      'mag': 2.1,
      'type': 'mbLg',
      'zone': 'Golfo de Cádiz',
      'reg': 'cadiz',
      'depth': 18,
      'date': '10/11/2026',
      'time': '07:12',
      'age': 0,
      'rev': false,
    },
    {
      'mag': 3.2,
      'type': 'mbLg',
      'zone': 'Alborán Sur',
      'reg': 'estrecho',
      'depth': 12,
      'date': '09/11/2026',
      'time': '23:48',
      'age': 1,
      'rev': false,
    },
    {
      'mag': 1.8,
      'type': 'mbLg',
      'zone': 'Atarfe (Granada)',
      'reg': 'andalucia',
      'depth': 9,
      'date': '09/11/2026',
      'time': '19:05',
      'age': 1,
      'rev': true,
    },
    {
      'mag': 5.1,
      'type': 'Mw',
      'zone': 'Cabo de San Vicente',
      'reg': 'cadiz',
      'depth': 33,
      'date': '08/11/2026',
      'time': '03:22',
      'age': 3,
      'rev': true,
    },
    {
      'mag': 2.6,
      'type': 'mbLg',
      'zone': 'Lorca (Murcia)',
      'reg': 'resto',
      'depth': 7,
      'date': '07/11/2026',
      'time': '14:40',
      'age': 4,
      'rev': true,
    },
    {
      'mag': 3.8,
      'type': 'mbLg',
      'zone': 'Tenerife (Canarias)',
      'reg': 'resto',
      'depth': 24,
      'date': '06/11/2026',
      'time': '11:17',
      'age': 5,
      'rev': true,
    },
    {
      'mag': 1.5,
      'type': 'mbLg',
      'zone': 'Ronda (Málaga)',
      'reg': 'andalucia',
      'depth': 5,
      'date': '05/11/2026',
      'time': '22:03',
      'age': 6,
      'rev': true,
    },
    {
      'mag': 4.1,
      'type': 'mbLg',
      'zone': 'Alborán Norte',
      'reg': 'estrecho',
      'depth': 15,
      'date': '28/10/2026',
      'time': '16:55',
      'age': 14,
      'rev': true,
    },
  ];

  List<Map<String, dynamic>> get terremotosFiltrados {
    final dias = switch (periodo) {
      '24 h' => 1,
      '7 días' => 7,
      '30 días' => 30,
      _ => 999,
    };

    return terremotos.where((t) {
      final cumplePeriodo = t['age'] < dias;
      final cumpleMagnitud = t['mag'] >= magnitudMinima;
      final cumpleZona = zona == 'all' || t['reg'] == zona;

      return cumplePeriodo && cumpleMagnitud && cumpleZona;
    }).toList();
  }

  String convertirHora(String hora) {
    if (horaLocal) return hora;

    final partes = hora.split(':');
    int horas = int.parse(partes[0]);
    final minutos = partes[1];

    horas = (horas - 1 + 24) % 24;

    return '${horas.toString().padLeft(2, '0')}:$minutos';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      body: SafeArea(
        child: Column(
          children: [
            MainHeader(
              periodo: periodo,
              magnitudMinima: magnitudMinima,
              zona: zona,
              onPeriodoChanged: (valor) {
                setState(() => periodo = valor);
              },
              onMagnitudChanged: (valor) {
                if (valor != null) {
                  setState(() => magnitudMinima = valor);
                }
              },
              onZonaChanged: (valor) {
                if (valor != null) {
                  setState(() => zona = valor);
                }
              },
              onMenuTap: () {
                showGeneralDialog(
                  context: context,
                  barrierDismissible: true,
                  barrierLabel: 'Cerrar menú',
                  barrierColor: Colors.black54,
                  transitionDuration: const Duration(milliseconds: 300),
                  pageBuilder: (context, animation, secondaryAnimation) {
                    return const Menu();
                  },
                  transitionBuilder:
                      (context, animation, secondaryAnimation, child) {
                        final desplazamiento = CurvedAnimation(
                          parent: animation,
                          curve: Curves.easeOutCubic,
                        );

                        return SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(-1, 0),
                            end: Offset.zero,
                          ).animate(desplazamiento),
                          child: child,
                        );
                      },
                );
              },
            ),

            // RESUMEN Y HORA
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${terremotosFiltrados.length} seísmos · $periodo',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0B2545),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        _botonHora('Local', true),
                        _botonHora('UTC', false),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  horaLocal
                      ? 'Actualizado hace 2 min · Horas en hora local de España'
                      : 'Actualizado hace 2 min · Horas en UTC',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
            ),

            // LISTA DE TERREMOTOS
            Expanded(
              child: terremotosFiltrados.isEmpty
                  ? const Center(
                      child: Text(
                        'No hay terremotos con estos filtros',
                        style: TextStyle(color: Color(0xFF64748B)),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(
                        left: 12,
                        right: 12,
                        bottom: 8,
                      ),
                      itemCount: terremotosFiltrados.length,
                      itemBuilder: (context, index) {
                        final terremoto = terremotosFiltrados[index];

                        return EarthquakeItem(
                          magnitud: (terremoto['mag'] as num).toDouble(),
                          tipo: terremoto['type'],
                          zona: terremoto['zone'],
                          profundidad: terremoto['depth'],
                          fecha: terremoto['date'],
                          hora: convertirHora(terremoto['time']),
                          revisado: terremoto['rev'],
                        );
                      },
                    ),
            ),

            // BARRA INFERIOR
            MainBottomBar(
              onMapTap: () {
                // Aquí se conectará la pantalla del mapa.
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _botonHora(String texto, bool local) {
    final seleccionado = horaLocal == local;

    return GestureDetector(
      onTap: () {
        setState(() => horaLocal = local);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: seleccionado ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          texto,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: seleccionado
                ? const Color(0xFF0B2545)
                : const Color(0xFF334155),
          ),
        ),
      ),
    );
  }
}
