# Cuaderno: app de entreno para iPhone

Una app de entreno personal **sin servidores, sin cuentas y sin IA dentro**. Todo vive en una carpeta tuya (mejor en iCloud Drive). Tu coach es un chat de Claude en el Mac que lee lo que apuntas en esa carpeta y te escribe el plan en ella.

No tiene nada de una persona concreta: cualquiera puede instalarla, elegir su propia carpeta y usar su propio chat de Claude como coach.

## Qué hace

- **Hoy**: arriba, la semana de lunes a domingo, con un disco por sesión (lleno si está hecha, hueco si falta, a trazos si la saltaste). Toca un día para ver sus sesiones. Puedes **mover** una sesión a otro día (arrastrándola a la tira o con «Mover a…»), **cambiarla** por otra o cambiar dos días, **hacer hoy** otra sesión pendiente, **saltarla** con un motivo para tu coach y **deshacer**. Si algo se quedó sin hacer, Hoy te lo propone. Tu coach ve los cambios en `log/changes/`; su plan no se toca.
- Check-in del día (energía, sueño, regla, dolor, motivación, si te apetece bici). Con eso la app elige la versión de la sesión (normal, suave, rodilla, bici…) siguiendo `rules.json` y te dice por qué en una línea. Luego apuntas cada serie: en gris sale lo que manda el plan y, si dejas un campo vacío, se guarda eso. Temporizador de descanso, terminar y compartir el resumen.
- **Semana**: el plan día a día, con lo hecho, lo no hecho, lo movido y lo saltado, y los textos del coach.
- **Objetivos**: carrera (previsión de tiempo, tirada larga, km por semana), fuerza (1RM estimado), habilidades (escalera de hitos que avanza sola con tus registros), constancia y bici, con gráficas.
- **Actividades**: tus carreras y salidas en bici de COROS, con el recorrido en el mapa, parciales con FC por km y tiempo en zonas.
- **Insights**: avisos automáticos según `rules.json` (subidas de km demasiado fuertes, rodajes suaves con la FC alta, noches malas, rachas, récords, si llegas a tiempo a cada objetivo) y los textos del coach.
- **Notas**: mensajes libres para tu coach.
- **Ajustes**: carpeta de datos, perfil, objetivos, importar de la web antigua y copia de seguridad.

Con más de 5 pestañas, iOS agrupa Insights, Notas y Ajustes en «Más».

## Conectar COROS (opcional)

1. En la app: **Más → Ajustes → COROS**. Escribe el correo y la contraseña de tu cuenta de COROS, elige la región (**Europa** si tu cuenta es europea) y pulsa **Guardar y probar**.
2. La contraseña se guarda **solo en el llavero de este iPhone**: no va a la carpeta ni a ningún otro sitio.
3. A partir de ahí, cada vez que abres la app (como mucho cada 30 minutos) descarga lo nuevo a la carpeta `coros/` (para ti y para tu coach), rellena la carrera o la bici del día si no la apuntaste y añade duración y FC media a tus entrenos.
4. Para quitarla: **Borrar mi cuenta de COROS de este iPhone**.

Usa una conexión no oficial con la web de COROS Training Hub (solo lectura). Si COROS cambia su web, puede dejar de funcionar; el resto de la app sigue igual.

## La carpeta de datos

La primera vez la app te pide una carpeta:

- **Elegir carpeta en iCloud Drive** (recomendado). Crea antes una carpeta, por ejemplo `iCloud Drive/Cuaderno`, desde la app Archivos o desde el Mac. Así el coach la ve en el Mac.
- **Usar solo este iPhone**: la carpeta queda dentro de la app (Archivos → En mi iPhone → Cuaderno). Útil sin iCloud, pero el coach no la verá.
- **Probar con datos de ejemplo**: carga una usuaria ficticia (Marta Ejemplo) para ver cómo funciona todo.

La app copia en la carpeta `COACH.md` (las instrucciones para el coach), `schemas/` (el formato de cada archivo), `rules.json` y un catálogo de ejercicios. Después te pide tu perfil.

Si no hay internet, la app trabaja con una copia en el iPhone y sube los cambios cuando vuelve la conexión. Si mientras tanto el coach cambió tu perfil u objetivos, se queda la versión del coach (te avisa en Ajustes).

## Tu coach (Claude en el Mac)

1. Abre un chat de Claude que pueda leer y escribir archivos en tu Mac (por ejemplo, Claude Code o la app de escritorio con acceso a carpetas) y dale acceso a la carpeta `Cuaderno` de iCloud Drive (en el Mac está en `~/Library/Mobile Documents/com~apple~CloudDocs/Cuaderno`).
2. Dile: «Eres mi coach. Lee COACH.md y sigue ese protocolo». Cuéntale tus objetivos.
3. Cada semana: «Revisa mi semana y escribe el plan de la siguiente».

El coach escribe `plan/AAAA-Www.json`, `goals.json` y textos en `coach/`. La app escribe tus registros en `log/`. Todo el formato está en `COACH.md` y `schemas/`; en `ios/Examples` hay una carpeta completa de ejemplo.

## Instalarla en el iPhone

Necesitas un Mac con **Xcode** (gratis en la App Store), tu **Apple ID** (no hace falta pagar) y el cable del iPhone.

1. **Descarga el proyecto.** En GitHub, **Code → Download ZIP** y descomprímelo.
2. **Abre** `ios/Cuaderno.xcodeproj` con doble clic.
3. **Añade tu Apple ID a Xcode:** **Xcode → Settings… → Accounts**, botón **+** → **Apple ID**.
4. **Elige tu equipo:** en la columna izquierda pulsa **Cuaderno** (icono azul), target **Cuaderno**, pestaña **Signing & Capabilities**, y en **Team** elige tu nombre («Personal Team»). Si dice que el identificador ya existe, cambia **Bundle Identifier** por algo tuyo (`com.tunombre.cuaderno`).
5. **Conecta el iPhone** con el cable, desbloquéalo y pulsa **Confiar** si te lo pregunta.
6. **Activa el Modo desarrollador:** en el iPhone, **Ajustes → Privacidad y seguridad → Modo de desarrollador** → actívalo → **Reiniciar** → **Activar**.
7. **Elige tu iPhone** arriba en el centro de Xcode y pulsa **▶** (Cmd+R).
8. **Confía en tu Apple ID:** la primera vez, en el iPhone ve a **Ajustes → General → VPN y gestión de dispositivos**, toca tu Apple ID y pulsa **Confiar**. Vuelve a pulsar **▶**.

### Cada 7 días

Con un Apple ID gratis la app caduca a los 7 días (tus datos no se pierden: están en tu carpeta). Para renovarla: conecta el iPhone, abre el proyecto en Xcode y pulsa **▶**. **No borres la app** del iPhone; si lo haces, solo tendrás que volver a elegir la carpeta.

## Apple Salud (opcional)

La app puede leer de Salud las carreras, salidas en bici y entrenos de fuerza que guarda tu reloj (rellena la sesión del día y añade duración y FC media, igual que con COROS) y guardar en Salud los entrenos de fuerza que terminas en el cuaderno (si el reloj no los grabó ya). Si tienes COROS conectado y además en Salud, no cuenta dos veces la misma actividad.

**Está desactivada al instalar.** Con un Apple ID gratis no está claro que Apple permita el permiso de Salud. Así la primera instalación funciona seguro. Para probarla:

1. En Xcode, pulsa **Cuaderno** (icono azul) → target **Cuaderno** → **Build Settings**, busca **HEALTHKIT** y cámbialo de **NO** a **YES**.
2. Pulsa **▶**. Si Xcode da un error de firma que menciona **HealthKit**, tu cuenta gratis no lo permite: vuelve a poner **NO** y pulsa **▶** otra vez. La app funciona igual sin Salud.
3. En la app: **Más → Ajustes → Apple Salud → Sincronizar con Salud**. iOS te preguntará qué datos compartir; pulsa **Activar todo** y **Continuar**.

**Que COROS escriba en Salud:** en la app **COROS** del iPhone, ve a **Perfil → Ajustes → Aplicaciones de terceros → Salud** (el nombre exacto puede cambiar según la versión) y actívalo. Luego, en la app **Salud** → tu foto → **Apps** → **COROS**, permite que escriba **Entrenos** y **Frecuencia cardiaca**.

## Pasar los entrenos de la web antigua

En la web: **Historial → Copia de seguridad** y copia el texto. En la app: **Ajustes → Importar de la web antigua**, **Pegar** e **Importar**. Los ejercicios importados llevan los ids de la web (`B-dl`…); el coach puede darles nombre en `library/exercises.json`.

## Para quien mantenga el código

- Proyecto generado con [XcodeGen](https://github.com/yonaskolb/XcodeGen) desde `project.yml` (`xcodegen generate`). El `.xcodeproj` va incluido.
- `Template/`: lo que se copia a una carpeta nueva (`COACH.md`, `schemas/`, `rules.json`, catálogo). `Examples/`: datos de una usuaria ficticia para la semana 2026-W51.
- Tests: `xcodebuild test -project Cuaderno.xcodeproj -scheme Cuaderno -destination 'platform=iOS Simulator,name=iPhone 17'`. Los de interfaz guardan capturas en `SCREENSHOT_DIR` (pásalo como `TEST_RUNNER_SCREENSHOT_DIR`). `CUADERNO_CARPETA` y `CUADERNO_HOY` fijan carpeta y fecha en pruebas.
- `HEALTHKIT` (YES/NO) en `project.yml` elige `Cuaderno/Entitlements/Health-YES|NO.entitlements` y la condición `HEALTH_YES`.
- Sin capacidades de pago: ni push, ni App Groups, ni iCloud (la carpeta se elige con el selector de documentos y se recuerda con un marcador de seguridad).
