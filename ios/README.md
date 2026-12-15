# Cuaderno de entreno para iPhone

Es la misma app que la web (bmontesc.github.io/cuaderno-entreno), pero instalada en el iPhone:

- Días A, B, C y Carrera, con sus bloques, superseries, descansos y estiramientos con temporizador.
- Los números en gris son la propuesta de Ester. Si dejas un campo vacío, se guarda lo que estaba en gris al tocar **Terminar entreno** o **Enviar a Ester**.
- **Enviar a Ester** y **Enviar la semana a Ester** mandan el mismo texto que la web (por WhatsApp, Mensajes…).
- **Copia de seguridad** e **Importar** usan el mismo código que la web, así que puedes pasar tus entrenos de la web a la app y al revés.
- Todo se guarda solo en el móvil. Sin cuentas y sin servidor.
- La rutina la sigue escribiendo Ester en `index.html`. La app la descarga cada vez que se abre; sin internet usa la última que descargó.

## Lo que necesitas

- Un Mac con **Xcode** (gratis en la App Store del Mac).
- Tu **Apple ID** (el mismo del iPhone vale). No hace falta pagar la cuenta de desarrollador.
- El iPhone y su cable.

## Instalarla por primera vez

1. **Descarga el proyecto.** En la página del repositorio en GitHub, pulsa **Code → Download ZIP** y descomprímelo (o usa `git clone` si sabes).
2. **Abre el proyecto.** Entra en la carpeta `ios` y haz doble clic en **Cuaderno.xcodeproj**. Se abre Xcode.
3. **Añade tu Apple ID a Xcode.** Menú **Xcode → Settings… → Accounts**, botón **+** abajo a la izquierda → **Apple ID** → escribe tu correo y contraseña.
4. **Elige tu equipo.** En la columna de la izquierda pulsa el icono azul **Cuaderno**. En el centro, elige el target **Cuaderno** y la pestaña **Signing & Capabilities**. En **Team** elige tu nombre (pone «Personal Team»).
   - Si sale un error de que el identificador ya existe, cambia **Bundle Identifier** por algo tuyo, por ejemplo `com.tunombre.cuaderno`.
5. **Conecta el iPhone** al Mac con el cable. Desbloquéalo y, si pregunta **¿Confiar en este ordenador?**, pulsa **Confiar** y pon el código.
6. **Activa el Modo desarrollador en el iPhone.** **Ajustes → Privacidad y seguridad → Modo de desarrollador** (está abajo del todo) → actívalo → **Reiniciar**. Al encender, confirma con **Activar** y tu código.
   - Si no aparece la opción, vuelve a conectar el iPhone con Xcode abierto y mira otra vez.
7. **Elige el iPhone en Xcode.** Arriba, en el centro de la ventana, pulsa donde pone el nombre de un simulador y elige tu iPhone.
8. **Instala.** Pulsa el botón **▶** (o Cmd+R). La primera vez tarda un poco.
9. **Confía en ti misma como desarrolladora.** La primera vez el iPhone dirá que el desarrollador no es de confianza. Ve a **Ajustes → General → VPN y gestión de dispositivos**, toca tu Apple ID y pulsa **Confiar**.
10. Vuelve a pulsar **▶** en Xcode (o abre **Cuaderno** en el iPhone). ¡Lista!

## Cada 7 días: reinstalar

Con un Apple ID gratis, Apple deja usar la app solo **7 días**. Después no abre (no se pierde nada: tus entrenos siguen en el móvil).

Para renovarla:

1. Conecta el iPhone al Mac.
2. Abre **ios/Cuaderno.xcodeproj** en Xcode.
3. Elige tu iPhone arriba y pulsa **▶**.

Eso es todo: se reinstala encima y conserva los datos. **No borres la app** del iPhone, porque eso sí borra los entrenos. Por si acaso, de vez en cuando toca **Historial → Copia de seguridad** y guárdate el código (por ejemplo, mándatelo por WhatsApp).

## Pasar los entrenos de la web a la app

1. En la web (Safari), ve a **Historial → Copia de seguridad** y copia el texto.
2. En la app, ve a **Historial → Importar**, pulsa **Pegar** y después **Importar**.

Al revés funciona igual: **Copia de seguridad** en la app e **Importar** en la web.

## Para quien mantenga el código

- Proyecto generado con [XcodeGen](https://github.com/yonaskolb/XcodeGen) a partir de `project.yml` (`brew install xcodegen && xcodegen generate`). El `.xcodeproj` está incluido, así que no hace falta para instalar.
- `Cuaderno/Resources/plan.json` es la copia de la rutina que va dentro de la app por si se abre sin internet. Se actualiza con `scripts/update-bundled-plan.sh`. Un test avisa si no coincide con `index.html`.
- Tests: `xcodebuild test -project Cuaderno.xcodeproj -scheme Cuaderno -destination 'platform=iOS Simulator,name=iPhone 17'`. Los de lógica comparan con lo que sale al ejecutar las funciones de `index.html`; el de interfaz recorre un día B y guarda capturas en `SCREENSHOT_DIR` (pásalo como `TEST_RUNNER_SCREENSHOT_DIR`).
