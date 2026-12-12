# mandops — usar mandos de PS4 con la PS5

CLI para macOS que detecta y prueba mandos de PS4 (DualShock 4) y lanza el mismo **puente ciego** que la app [DualBridge](../README.md).

`./mandops bridge` configura un perfil de [chiaki-ng](https://github.com/streetpea/chiaki-ng) **sin vídeo ni audio** en el Mac. Tú miras la PS5 por HDMI en el televisor. El Mac solo reenvía los botones: mando → Mac → red local → PS5. No hay retardo de vídeo (no estás viendo el stream). Sí hay algo de latencia de entrada; baja con el mando por USB y la PS5 por cable.

El autor lo ha usado así con un DualShock 4 y una PS5 reales.

## Lo primero: lo que se puede y lo que no

| Situación | ¿Funciona el mando de PS4? |
|---|---|
| Mando de PS4 conectado **a la consola PS5**, jugando a un **juego de PS5** | ❌ No. La PS5 solo acepta el DualSense en juegos de PS5. |
| Mando de PS4 conectado **a la consola PS5**, jugando a un **juego de PS4** | ✅ Sí, de forma nativa (empareja el mando en la PS5 como cualquier otro). |
| Mando de PS4 en el Mac, **puente ciego** (`./mandops bridge` o la app DualBridge): chiaki-ng sin vídeo ni audio, imagen de la PS5 por HDMI en la tele | ✅ Sí, también en juegos de PS5. Sin retardo de vídeo. Los botones van por la red local, así que queda latencia de entrada. |
| Mando de PS4 en el Mac y **vídeo de la PS5 en la pantalla del Mac** (`./mandops play`) | ✅ Sí, con cualquier juego, incluidos los de PS5, más el retardo del vídeo comprimido. |
| Un programa en el Mac que haga pasar el mando de PS4 por DualSense | ❌ No. macOS no puede actuar como mando Bluetooth de la consola, y la PS5 exige el DualSense en los juegos de PS5. |
| Adaptador USB de hardware en la PS5 | Puede valer, según el fabricante. No es la única forma de jugar en la tele: el puente ciego de arriba hace eso sin adaptador. |

## Qué hace `mandops`

- `./mandops bridge` — **Puente ciego**: perfil de chiaki-ng sin vídeo ni audio. Juegas mirando la tele de la PS5. El Mac reenvía los botones por la red local.
- `./mandops list` — lista los mandos conectados al Mac, dice si es DualShock 4 o DualSense.
- `./mandops test` — prueba en vivo: sticks, gatillos, cruceta y todos los botones.
- `./mandops play` — abre **PS Remote Play** o **chiaki-ng** para jugar viendo la pantalla del Mac (aquí sí hay retardo de vídeo).
- `./mandops tv` — ayuda a conectar el Mac a la tele por HDMI (otro camino: ver el streaming del Mac en la tele, no el puente ciego).
- `./mandops selftest` — comprueba que el decodificado de los informes del mando es correcto.

## Instalación

```bash
cd mandops
./build.sh
```

Compilar solo necesita Swift, el de las herramientas de desarrollo de macOS (`xcode-select --install` si no tienes `swiftc`). El binario no enlaza bibliotecas de terceros y la compilación no descarga nada.

Para `bridge` (y para `play` si eliges chiaki-ng) hace falta **chiaki-ng instalado aparte**. No va dentro de `mandops` ni de DualBridge: es un programa externo, licencia AGPL-3.0, y se lanza tal cual.

```bash
brew install --cask streetpea/streetpea/chiaki-ng
```

El Mac y la PS5 tienen que estar en la **misma red local**, con *Uso a distancia* activado en la consola.

## Camino A — Puente ciego: juegos de PS5 en la tele, mando de PS4 en el Mac

Es el camino de DualBridge. La imagen sale de la PS5 por HDMI. En el Mac no hay vídeo ni audio de la sesión.

1. **Empareja el mando de PS4 con el Mac**: mantén pulsados **SHARE + botón PS** hasta que la barra de luz parpadee rápido. Aparecerá en *Ajustes del Sistema → Bluetooth* como "Wireless Controller". Mejor por cable USB: menos latencia de entrada que por Bluetooth.
2. Comprueba que el Mac lo ve: `./mandops list` y luego `./mandops test`.
3. **Prepara la PS5** (una sola vez):
   - *Ajustes → Sistema → Uso a distancia* → activa **Habilitar Uso a distancia** (en la consola en inglés: Remote Play).
   - *Ajustes → Sistema → Ahorro de energía → Funciones disponibles en modo reposo* → activa **Mantener conexión a Internet** y **Activar PS5 desde la red** (así chiaki-ng puede encenderla desde reposo).
4. **Registra la consola en chiaki-ng** (la primera vez; `./mandops bridge` abre la ventana si aún no está registrada):
   1. Con el Mac y la PS5 en la misma red, la consola aparece sola en la ventana principal (si no aparece, se puede añadir a mano por IP: *Ajustes → Sistema → Información del sistema* en la PS5 muestra la IPv4).
   2. chiaki-ng pide iniciar sesión con **PSN** (el mismo usuario que usa la PS5). Se abre una página de Sony en el navegador: inicia sesión, copia la **URL de redirección** y pégala en chiaki-ng para crear el token.
   3. Pulsa sobre el panel de la consola y elige **registro automático** si aparece la etiqueta "Automatic Registration Available". Si no, en la PS5 ve a *Ajustes → Sistema → Uso a distancia → Vincular dispositivo* para que salga un código en pantalla, escríbelo en el campo **PIN** de chiaki-ng y pulsa **Register**.
5. **Conecta** con `./mandops bridge` (o **Activar Puente** en la app). La ventana de chiaki-ng en el Mac queda en negro: es lo esperado, el vídeo está apagado. Mira la tele. Al conectar, la PS5 puede mostrar un código en el televisor; escríbelo en chiaki-ng (o guarda el PIN de la consola para no tener que repetirlo).
6. Dentro del juego el mando de PS4 se usa desde el Mac. Si algún botón no hace lo que esperas, revisa las opciones de mando en los ajustes de chiaki-ng.

La latencia que queda es la de los botones (y la del HDMI de la tele, si el modo de imagen procesa mucho). No es la del vídeo comprimido de Remote Play, porque ese vídeo no lo estás viendo. Para shooters muy sensibles, mando USB y PS5 por Ethernet importan.

## Camino B — Jugar viendo la PS5 en la pantalla del Mac

`./mandops play` abre PS Remote Play o chiaki-ng **con vídeo**. Sirve, y el mando de PS4 vale también en juegos de PS5, pero aquí sí ves el stream y el retardo de vídeo se nota. Lo mejor es el Mac y la PS5 por cable Ethernet. La consola puede seguir sacando imagen por HDMI, pero en este camino lo normal es mirar el Mac.

## Camino C — Juegos de PS4 en la PS5 con el mando de PS4

Conecta el mando de PS4 a la PS5 (USB o emparejándolo en *Ajustes → Accesorios*) y juega a cualquier juego de PS4. En los juegos de PS5 el mando no responde si va directo a la consola: es una limitación de la PS5, no un fallo del mando. Para esos juegos usa el camino A.

## Camino D — Adaptador USB

Hay adaptadores USB (marcas tipo Brook Wingman o Mayflash Magic) que se conectan a la PS5 y permiten usar mandos de PS4. Antes de comprar, comprueba en la web del fabricante que el modelo concreto indica compatibilidad con **juegos de PS5**, porque muchos solo funcionan con juegos de PS4. Es una alternativa de hardware, no un requisito: el camino A ya juega en la tele con el DualShock 4.

## Camino E — Arreglar o comprar el DualSense

Si el mando se ha roto por un golpe, un taller de electrónica suele cambiar el módulo del stick o la placa por poco dinero. Un DualSense nuevo es la otra solución para jugar en la consola, con el mando emparejado directo, a juegos de PS5.

## Si `./mandops test` no recibe datos

- El mando tiene que estar encendido y emparejado (o por cable).
- macOS puede pedir permiso de **Monitorización de entrada** para la app de terminal que uses (Ghostty, Terminal…). Actívalo en *Ajustes del Sistema → Privacidad y seguridad → Monitorización de entrada* y vuelve a abrir la terminal.

## Estado de las pruebas

- El puente ciego está probado por el autor con un **DualShock 4 real y una PS5 real**: el mando conectado al Mac controla la consola y la imagen se ve en el televisor por HDMI.
- `./mandops selftest` pasa el decodificado de los informes de DualShock 4 (USB y Bluetooth) y DualSense contra la definición de `hid-playstation.c` del kernel de Linux. Comprueba el parser, no la red ni chiaki-ng.
- `./mandops list`, `help` y `test` también se han arrancado sin mando, para ver el mensaje de ayuda y la salida con Q. Con el mando puesto, `./mandops test` es la prueba en vivo de sticks y botones.
