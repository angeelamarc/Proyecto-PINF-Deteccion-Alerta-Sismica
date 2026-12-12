// Menú lateral: accesos a información, consejos, glosario, ajustes y aviso legal.
import 'package:flutter/material.dart';
import 'package:frontend/layout/menu_option.dart';
import 'package:frontend/layout/menu_header.dart';
import 'package:frontend/layout/menu_footer.dart';

class Menu extends StatelessWidget {
  const Menu({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: 0.82,
          heightFactor: 1,
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topRight: Radius.circular(22),
                bottomRight: Radius.circular(22),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: SafeArea(
              child: Column(
                children: [
                  const MenuHeader(),

                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 16,
                      ),
                      children: [
                        MenuOption(
                          icono: Icons.info_outline,
                          titulo: 'Información',
                          descripcion:
                              'El ROA, su red sísmica y qué es un seísmo',
                          onTap: () {},
                        ),

                        MenuOption(
                          icono: Icons.shield_outlined,
                          titulo: 'Consejos',
                          descripcion:
                              'Qué hacer antes, durante y después',
                          onTap: () {},
                        ),

                        MenuOption(
                          icono: Icons.menu_book_outlined,
                          titulo: 'Glosario',
                          descripcion:
                              'Epicentro, magnitud, mbLg, Mw…',
                          onTap: () {},
                        ),

                        MenuOption(
                          icono: Icons.settings_outlined,
                          titulo: 'Ajustes',
                          descripcion: 'Avisos, hora y unidades',
                          onTap: () {},
                        ),

                        MenuOption(
                          icono: Icons.lock_outline,
                          titulo: 'Política de privacidad',
                          descripcion:
                              'Qué datos usamos y cuáles no',
                          onTap: () {},
                        ),

                        MenuOption(
                          icono: Icons.description_outlined,
                          titulo: 'Aviso legal',
                          descripcion:
                              'Datos informativos y provisionales',
                          onTap: () {},
                        ),
                      ],
                    ),
                  ),

                  const MenuFooter(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
