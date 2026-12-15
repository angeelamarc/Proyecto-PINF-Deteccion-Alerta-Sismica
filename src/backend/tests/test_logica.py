"""Pruebas de app/list/logica.py (lectura del ROA, avisos y copia en disco).

Sin red ni Firebase: se le pasan al proceso los eventos ya descargados y se
sustituye el envío a FCM por un registro. Se comprueba, sobre todo, que lo que
ya funcionaba (RF-20, RD-06, FCM) sigue funcionando junto a las mejoras de
`vistos`, `crear_aviso` y `vaciar_copia`.
"""

import copy
import json
import sys
from pathlib import Path

import pytest

BACKEND = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(BACKEND / "app" / "list"))  # logica.py usa imports sueltos

import logica  # noqa: E402

FIXTURE = Path(__file__).parent / "fixtures" / "ultimos.json"


def eventos():
    return copy.deepcopy(json.loads(FIXTURE.read_text(encoding="utf-8"))["eventos"])


@pytest.fixture(autouse=True)
def estado_limpio(monkeypatch, tmp_path):
    """Cada prueba parte de cero y no toca la copia real del repositorio."""
    monkeypatch.setattr(logica, "ARCHIVO_COPIA", str(tmp_path / "copia.json"))
    enviados = []
    monkeypatch.setattr(logica, "_avisar", lambda t: enviados.append(t.identificador))
    logica.vaciar_copia()
    yield enviados
    logica.vaciar_copia()


def test_primera_carga_es_silenciosa(estado_limpio):
    assert logica.procesar_terremotos(eventos()) == []
    assert len(logica.historial) == len(eventos())
    assert logica.pendientes_notificar == []
    assert estado_limpio == []  # y no se manda nada a FCM


def test_terremoto_nuevo_genera_aviso_y_push(estado_limpio):
    base = eventos()
    logica.procesar_terremotos(base)
    nuevo = copy.deepcopy(base[0])
    nuevo["id"] = "roa2026nuevo"
    nuevo["time"] = "2026-12-01T10:00:00Z"
    novedades = logica.procesar_terremotos(base + [nuevo])

    assert [t.identificador for t in novedades] == ["roa2026nuevo"]
    assert len(logica.pendientes_notificar) == 1
    aviso = logica.pendientes_notificar[0]
    assert aviso["motivo"] == "nuevo"
    assert aviso["magnitud_anterior"] is None
    assert aviso["identificador"] == "roa2026nuevo"
    assert estado_limpio == ["roa2026nuevo"]  # el push a FCM sigue saliendo


def test_historial_queda_ordenado_del_mas_reciente(estado_limpio):
    logica.procesar_terremotos(eventos())
    fechas = [t.fechaHoraUTC for t in logica.historial]
    assert fechas == sorted(fechas, reverse=True)


def test_cambio_de_magnitud_apreciable_y_revisado_avisa(estado_limpio):
    base = eventos()
    logica.procesar_terremotos(base)
    cambiado = copy.deepcopy(base)
    antes = cambiado[0]["mag"]
    cambiado[0]["mag"] = round(antes + 0.8, 1)
    cambiado[0]["updated"] = "2026-12-02T12:00:00Z"
    logica.procesar_terremotos(cambiado)

    assert len(logica.pendientes_notificar) == 1
    aviso = logica.pendientes_notificar[0]
    assert aviso["motivo"] == "magnitud_modificada"
    assert aviso["magnitud_anterior"] == antes
    assert estado_limpio == [cambiado[0]["id"]]


def test_cambio_minimo_de_magnitud_no_avisa_RF20(estado_limpio):
    base = eventos()
    logica.procesar_terremotos(base)
    cambiado = copy.deepcopy(base)
    cambiado[0]["mag"] = round(cambiado[0]["mag"] + 0.1, 1)  # < DELTA_APRECIABLE
    cambiado[0]["updated"] = "2026-12-02T12:00:00Z"
    logica.procesar_terremotos(cambiado)

    assert logica.pendientes_notificar == []
    assert estado_limpio == []
    # pero /terremotos sí muestra el dato corregido
    mag = next(t for t in logica.historial if t.identificador == cambiado[0]["id"]).magnitud
    assert mag == cambiado[0]["mag"]


def test_cambio_de_otro_campo_actualiza_sin_avisar(estado_limpio):
    base = eventos()
    logica.procesar_terremotos(base)
    cambiado = copy.deepcopy(base)
    cambiado[0]["zona"] = "Zona renombrada"
    cambiado[0]["updated"] = "2026-12-02T12:00:00Z"
    logica.procesar_terremotos(cambiado)

    assert logica.pendientes_notificar == []
    zona = next(t for t in logica.historial if t.identificador == cambiado[0]["id"]).zona
    assert zona == "Zona renombrada"


def test_mismo_json_dos_veces_no_hace_nada(estado_limpio):
    base = eventos()
    logica.procesar_terremotos(base)
    assert logica.procesar_terremotos(base) == []
    assert logica.pendientes_notificar == []


def test_id_repetido_en_la_misma_respuesta_gana_el_mas_reciente(estado_limpio):
    base = eventos()
    viejo = copy.deepcopy(base[0])
    nuevo = copy.deepcopy(base[0])
    viejo["mag"], viejo["updated"] = 1.0, "2026-11-01T00:00:00Z"
    nuevo["mag"], nuevo["updated"] = 4.0, "2026-12-01T00:00:00Z"
    logica.procesar_terremotos([nuevo, viejo] + base[1:])  # el viejo va después
    mag = next(t for t in logica.historial if t.identificador == base[0]["id"]).magnitud
    assert mag == 4.0


def test_evento_mal_formado_no_rompe_los_demas(estado_limpio):
    base = eventos()
    roto = {"id": "roto", "time": "esto no es una fecha", "lat": 0, "lon": 0, "mag": 1}
    sin_id = {"mag": 2}
    logica.procesar_terremotos(base + [roto, sin_id])
    assert len(logica.historial) == len(base)


def test_vaciar_copia_deja_todo_a_cero(estado_limpio):
    logica.procesar_terremotos(eventos())
    logica.vaciar_copia()
    assert logica.historial == [] and logica.vistos == {}
    assert json.loads(Path(logica.ARCHIVO_COPIA).read_text(encoding="utf-8")) == []
    assert logica.primera_carga_hecha is False
    # RD-06: sin datos no se puede presumir de frescura
    assert logica.estado()["stale"] is True


def test_tras_vaciar_la_siguiente_lectura_es_silenciosa(estado_limpio):
    logica.procesar_terremotos(eventos())
    logica.vaciar_copia()
    assert logica.procesar_terremotos(eventos()) == []
    assert logica.pendientes_notificar == []
    assert estado_limpio == []


def test_cargar_copia_recupera_y_no_avisa(estado_limpio):
    logica.procesar_terremotos(eventos())  # guarda la copia en disco
    n = len(logica.historial)
    logica.vistos.clear(); logica.eventos_crudos.clear(); logica.historial.clear()
    logica.primera_carga_hecha = False
    logica.cargar_copia()
    assert len(logica.historial) == n
    assert logica.pendientes_notificar == []


def test_estado_conserva_el_sobre_RD06(estado_limpio, monkeypatch):
    """Api.py devuelve generated/stale/edad_s: la app móvil lee 'stale'."""
    class Resp:
        def raise_for_status(self): pass
        def json(self): return {"stale": False, "eventos": eventos()}
    monkeypatch.setattr(logica.requests, "get", lambda *a, **k: Resp())
    logica.actualizar()
    e = logica.estado()
    assert set(e) == {"stale", "generated", "edad_s"}
    assert e["stale"] is False


def test_si_el_roa_dice_stale_se_propaga(estado_limpio, monkeypatch):
    class Resp:
        def raise_for_status(self): pass
        def json(self): return {"stale": True, "eventos": eventos()}
    monkeypatch.setattr(logica.requests, "get", lambda *a, **k: Resp())
    logica.actualizar()
    assert logica.estado()["stale"] is True


def test_fallo_de_descarga_marca_desactualizado(estado_limpio, monkeypatch):
    def falla(*a, **k):
        raise ConnectionError("sin red")
    monkeypatch.setattr(logica.requests, "get", falla)
    assert logica.actualizar() == []
    assert logica.desactualizado is True
