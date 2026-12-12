"""Punto de arranque del backend (reservado).

Hoy el servicio se lanza desde ``app/list`` con ``uvicorn Api:app``: allí vive
el endpoint que usa la app en pruebas. Este módulo está reservado para unificar
el arranque (``uvicorn app.main:app``) cuando se conecten el motor de avisos de
``app/services`` y el servicio de la lista en un solo proceso.

Mientras tanto no debe importarse: está vacío a propósito para que quede claro
que no es el punto de entrada real.
"""
