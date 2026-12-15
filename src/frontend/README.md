# SISMO — aplicación móvil

App de información sísmica del Real Observatorio de la Armada. Flutter, Android
como mínimo (también compila a web, que es como se revisa en el navegador).

El código de la app está en `lib/` y las pruebas en `test/`. Todo lo demás
(`android/`, `web/`, `linux/`, `windows/`, `macos/`) es andamiaje del framework:
se regenera solo y no se toca a mano salvo el icono y el manifest.

## Cómo se ejecuta

```bash
flutter pub get
flutter run                 # en el móvil conectado
flutter run -d chrome       # en el navegador
```

Para web hace falta un Chrome; en esta máquina se usa Brave:

```bash
export CHROME_EXECUTABLE=/usr/sbin/brave
flutter config --enable-web
```

## De dónde salen los datos

Hay dos modos, y se elige en **Ajustes**:

1. **Datos directos del ROA** (por defecto). La app consulta
   `http://150.214.94.17:20000/api/ultimos?dias=7` —el entorno de pruebas del
   ROA— y guarda copia en el móvil. Respeta un mínimo de 60 s entre consultas
   (RNF-09) y sigue funcionando sin conexión con lo último descargado.
2. **Servidor propio**. Si se compila con una dirección fijada:

   ```bash
   flutter build apk --release --dart-define=API_BASE=http://192.168.1.37:8000
   ```

   la app arranca en modo servidor y pide los datos a ese backend
   (`/terremotos`). Prioridad: **Ajustes > `API_BASE` > plataforma**.

No se accede nunca a los sistemas de producción del ROA (**RD-02**) y no hay
claves del ROA en el repositorio (**RNF-16**).

## Compilar

```bash
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk   # con JDK 21 Gradle falla

flutter build web --release                     # build/web
flutter build apk --release --split-per-abi     # ~19 MB por arquitectura
```

Conviene **`--split-per-abi`**: el APK universal pesa 54 MB y no se puede
enviar por Telegram (los bots cortan en 50 MB). Para un móvil moderno vale
`app-arm64-v8a-release.apk`.

La APK va firmada con la clave de depuración (`~/.android/debug.keystore`): sirve
para repartir y probar, **no** para Google Play, y si esa clave se pierde las
actualizaciones no se instalan encima de la anterior.

## Pruebas

```bash
flutter analyze
flutter test     # 15 pruebas
```

## Avisos push

Los avisos llegan por Firebase Cloud Messaging y los emite el Worker de
Cloudflare de `src/emisor/` (cron cada minuto), no la app. La app solo se
suscribe a `mg_mayor_1`, `mg_mayor_2` o `mg_mayor_3` según el umbral de Ajustes.

Dos cosas que cuestan horas la primera vez: con la app en primer plano FCM no
pinta nada, y MIUI mata la app en segundo plano si no se le quita la restricción
de batería. Está todo en **[NOTIFICACIONES.md](NOTIFICACIONES.md)**.

## Ubicación del usuario

Opcional (RF-09, RF-13). Se activa con el interruptor de **Ajustes** o con el botón
«Mi ubicación» del mapa; hasta entonces no se pide ningún permiso.

- Android pide solo `ACCESS_COARSE_LOCATION` (aproximada) y la lectura es de
  precisión baja: basta para «a 120 km» y se pide lo mínimo.
- La posición vive solo en memoria (`GestorApp.posicionUsuario`): no se guarda en
  disco, no se envía, y al apagar el interruptor se borra (RNF-13).
- La distancia se calcula en el móvil con la fórmula de haversine
  (`distanciaEntreKm`).
- El código está en `lib/resources/location/servicio_ubicacion.dart`; las pruebas
  usan un proveedor falso (`test/ubicacion_test.dart`).

Tras añadir la dependencia hay que ejecutar `flutter pub get`.

## Documentos de este directorio

- [MAPA.md](MAPA.md) — cómo está hecho el mapa: proyección, costa, zoom.
- [NOTIFICACIONES.md](NOTIFICACIONES.md) — trampas de los avisos en Android.
- [ICONO.md](ICONO.md) — de dónde sale el icono y cómo se exportó.
