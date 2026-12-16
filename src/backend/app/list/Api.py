"""Servicio HTTP del backend (FastAPI) para pruebas locales.

Expone la lista de terremotos y las alertas pendientes que calcula
``logica.py``. Se arranca desde esta carpeta con ``uvicorn Api:app`` (por eso
los imports son relativos al directorio y no al paquete). En producción el
servicio de datos es el propio ROA: este backend solo hace falta para probar
el motor de avisos y el envío a FCM sin depender del móvil.
"""
import threading
from contextlib import asynccontextmanager
from fastapi.middleware.cors import CORSMiddleware
from fastapi import FastAPI
import logica


# NUEVO: al arrancar el servidor se carga la copia del disco y se lanza
# el bucle que lee el origen cada X segundos en segundo plano.
@asynccontextmanager
async def al_arrancar(app: FastAPI):
    # Según VACIAR_COPIA_AL_ARRANCAR (en logica.py) se empieza de cero o se
    # recupera la copia anterior.
    if logica.VACIAR_COPIA_AL_ARRANCAR:
        logica.vaciar_copia()
    else:
        logica.cargar_copia()
    threading.Thread(target=logica.bucle_automatico, daemon=True).start()
    yield


app = FastAPI(title="Servicio", lifespan=al_arrancar)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],     # desarrollo: cualquier origen
    allow_methods=["*"],     # GET, POST...
    allow_headers=["*"],
)

@app.get("/terremotos")
def listar_terremotos():
    # CAMBIO: sobre con la frescura de los datos (RD-06). Antes era una lista
    # pelada y la app no podía distinguir datos frescos de datos de hace horas.
    estado = logica.estado()
    with logica.candado:
        eventos = list(logica.historial)
    return {
        "generated": estado["generated"],
        "stale": estado["stale"],
        "edad_s": estado["edad_s"],
        "n": len(eventos),
        "eventos": eventos,
    }


@app.get("/notificaciones")
def obtener_notificaciones():
    # Cada elemento es un aviso con las líneas "motivo" ("nuevo" o
    # "magnitud_modificada") y "magnitud_anterior".
    # Se coge el candado para no perder avisos si el bucle automático añade uno
    # justo mientras copiamos y vaciamos la lista.
    with logica.candado:
        alertas = list(logica.pendientes_notificar)
        logica.pendientes_notificar.clear()
    return alertas


@app.post("/actualizar")
def leer_ahora():
    # Lectura manual: lee el origen en este instante
    nuevos = logica.actualizar()
    return {
        "nuevos_detectados": len(nuevos),
        "terremotos": nuevos,
    }
