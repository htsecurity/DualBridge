# mandops — usar mandos de PS4 con la PS5

Herramienta para macOS que detecta y prueba tus mandos de PS4 (DualShock 4), y que
lanza el "puente por Mac" que **sí** funciona para jugar a la PS5 con ellos.

## Lo primero: lo que se puede y lo que no

| Situación | ¿Funciona el mando de PS4? |
|---|---|
| Mando de PS4 conectado **a la consola PS5**, jugando a un **juego de PS5** | ❌ No. La PS5 solo acepta el DualSense en juegos de PS5. |
| Mando de PS4 conectado **a la consola PS5**, jugando a un **juego de PS4** | ✅ Sí, funciona de forma nativa (empareja el mando en la PS5 como cualquier otro). |
| Mando de PS4 en el Mac, **PS5 transmitida al Mac** (streaming) | ✅ Sí, con **cualquier** juego, incluidos los de PS5. |
| Un programa en el Mac que "engañe" a la PS5 para ver el mando de PS4 como DualSense | ❌ No existe ni es posible: macOS no puede actuar como mando Bluetooth para la consola, y la PS5 exige el mando oficial en los juegos de PS5. |

Es decir: **no hay forma de adaptar el mando de PS4 para jugar en el televisor a juegos
de PS5**, salvo con un adaptador USB de hardware (ver más abajo). Lo que sí hay es el
puente por Mac: la PS5 se ve en la pantalla del Mac y el mando de PS4 se conecta al Mac.

## Qué hace `mandops`

- `./mandops bridge` — **Puente ciego**: configura un perfil de chiaki-ng sin vídeo ni audio en el Mac para jugar mirando directamente la tele de la PS5 con la mínima latencia.
- `./mandops list` — lista los mandos conectados al Mac, dice si es DualShock 4 o DualSense.
- `./mandops test` — prueba en vivo: sticks, gatillos, cruceta y todos los botones.
- `./mandops play` — abre **PS Remote Play** o **chiaki-ng** para jugar viendo la pantalla del Mac.
- `./mandops tv` — ayuda a conectar el Mac a la tele por HDMI.
- `./mandops selftest` — comprueba internamente que el decodificado de los informes del mando es correcto.

## Instalación

```bash
cd mandops
./build.sh
```

Solo necesita Swift, que ya viene con las herramientas de desarrollo de macOS. No usa
dependencias externas ni internet.

## Camino A — Jugar a la PS5 en el Mac con el mando de PS4 (gratis)

1. **Empareja el mando de PS4 con el Mac**: mantén pulsados **SHARE + botón PS** hasta que
   la barra de luz parpadee rápido. Aparecerá en *Ajustes del Sistema → Bluetooth* como
   "Wireless Controller". También vale por cable USB.
2. Comprueba que el Mac lo ve: `./mandops list` y luego `./mandops test`.
3. **Prepara la PS5** (una sola vez):
   - *Ajustes → Sistema → Remote Play* → activa **Habilitar Remote Play**.
   - *Ajustes → Sistema → Ahorro de energía → Funciones disponibles en modo reposo* →
     activa **Mantener conexión a Internet** y **Activar PS5 desde la red**
     (así chiaki-ng puede encenderla desde reposo).
4. **Registra la consola en chiaki-ng** (`./mandops play`):
   1. Con el Mac y la PS5 en la misma red, la consola aparece sola en la ventana principal
      (si no aparece, se puede añadir a mano por IP: *Ajustes → Sistema → Información del
      sistema* en la PS5 muestra la IPv4).
   2. chiaki-ng pide iniciar sesión con **PSN** (el mismo usuario que usa la PS5). Se abre
      una página de Sony en el navegador: inicia sesión, copia la **URL de redirección**
      y pégala en chiaki-ng para crear el token.
   3. Pulsa sobre el panel de la consola y elige **registro automático** si aparece la
      etiqueta "Automatic Registration Available". Si no, en la PS5 ve a
      *Ajustes → Sistema → Remote Play → Vincular dispositivo* para que salga un código
      en pantalla, escríbelo en el campo **PIN** de chiaki-ng y pulsa **Register**.
5. **Conecta**: pulsa sobre la consola registrada. Al conectar, la PS5 puede mostrar un
   código en el televisor; escríbelo en chiaki-ng (o guarda el PIN de la consola para no
   tener que repetirlo).
6. Dentro del juego el mando de PS4 se usa directamente. Si algún botón no hace lo que
   esperas, revisa las opciones de mando en los ajustes de chiaki-ng.

Notas: el streaming añade algo de latencia (perfecto para casi todo, no ideal para
shooters competitivos), y la calidad depende del WiFi. Lo mejor es el Mac por cable
Ethernet y la PS5 también por cable. La consola sigue mostrando la imagen en el
televisor, pero los controles llegan desde el Mac, así que lo normal es jugar mirando
la pantalla del Mac.

## Camino B — Juegos de PS4 en la PS5 con el mando de PS4

Conecta el mando de PS4 a la PS5 (USB o emparejándolo en *Ajustes → Accesorios*) y
juega a cualquier juego de PS4. En los juegos de PS5 el mando no responde: es una
limitación de la consola, no un fallo del mando.

## Camino C — Adaptador USB (si quieres jugar en el televisor a juegos de PS5)

Hay adaptadores USB de terceros (marcas tipo Brook Wingman o Mayflash Magic) que se
conectan a la PS5 y permiten usar mandos de PS4. Antes de comprar, comprueba en la web
del fabricante que el modelo concreto indica compatibilidad con **juegos de PS5**, porque
muchos solo funcionan con juegos de PS4. Es la única vía real sin DualSense.

## Camino D — Arreglar o comprar el DualSense

Si el mando se ha roto por un golpe, un taller de electrónica suele cambiar el módulo
del stick o la placa por poco dinero. Un DualSense nuevo es la solución definitiva para
jugar en la consola a juegos de PS5.

## Si `./mandops test` no recibe datos

- El mando tiene que estar encendido y emparejado (o por cable).
- macOS puede pedir permiso de **Monitorización de entrada** para la app de terminal que
  uses (Ghostty, Terminal…). Actívalo en *Ajustes del Sistema → Privacidad y seguridad →
  Monitorización de entrada* y vuelve a abrir la terminal.

## Estado de las pruebas

- `./mandops selftest` pasa correctamente: valida el decodificado de los informes de
  DualShock 4 (USB y Bluetooth) y DualSense contra la definición de `hid-playstation.c`
  del kernel de Linux.
- `./mandops list`, `help` y `test` (arranque, dibujado y salida con Q) se han probado
  en este Mac **sin ningún mando conectado**. El funcionamiento con un mando físico real
  no se ha podido verificar aquí: es lo primero que debes probar tú con `./mandops test`.
