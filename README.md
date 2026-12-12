<div align="center">

<img src="assets/icon_1024.png" width="128" height="128" alt="DualBridge Logo" />

# ⚡ DualBridge

**Usa tu mando antiguo de PS4 (DualShock 4) en juegos de PS5 a través de tu Mac: miras la consola por HDMI en el televisor y el Mac solo reenvía los botones.**

[![Descargar v1.0.0](https://img.shields.io/badge/Descargar-v1.0.0%20macOS-16F29E?style=for-the-badge&logo=apple&logoColor=000000)](https://github.com/htsecurity/DualBridge/releases/latest)
[![macOS 13+](https://img.shields.io/badge/macOS-13%2B%20SwiftUI-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](#requisitos)
[![Built with freevibe](https://img.shields.io/badge/Built%20with-freevibe%20%2B%20Gemini%204%20Neon-8F4DFF?style=for-the-badge)](#cómo-se-creó-este-proyecto)
[![API Cost < $5](https://img.shields.io/badge/Coste%20API-%3C%205%24-FF477A?style=for-the-badge)](#cómo-se-creó-este-proyecto)

</div>

---

## 🎮 La historia detrás de DualBridge

Se me rompió el mando de la PS5, no tenía un repuesto y hoy en día un DualSense nuevo está carísimo. Tenía por casa mis antiguos mandos de PS4 cogiendo polvo y pensé:

> *«¿Habrá alguna manera de poder seguir jugando a la PS5 aunque tenga el mando roto?»*

En la consola directamente Sony bloquea el DualShock 4 en juegos nativos de PS5. Así que monté **DualBridge**: una app nativa para macOS que convierte tu Mac en un **puente ciego** entre tu mando de PS4 y tu PS5. Tú sigues mirando la tele conectada por HDMI a la consola, así que no hay retardo de vídeo. Los botones sí hacen un viaje (mando → Mac → red local → PS5) y ese camino añade algo de latencia de entrada: se nota menos con el mando por cable USB y la PS5 por cable.

**Gracias a esto he podido volver a jugar al GTA VI sin tener que pasar por caja a por otro DualSense.**

---

## 📸 Capturas

### Puente conectado (jugando mirando la tele)
![DualBridge Conectado](assets/dualbridge-connected.png)

### Pantalla principal (listo para activar el puente)
![DualBridge Listo](assets/dualbridge-ready.png)

Capturas de los modos de demostración de la app (`--demo-connected` y `--demo-ready`). La IP, el nombre de la consola, el ping y el resto de datos en pantalla son ficticios: no hay una sesión real ni datos de una PS5.

El subtítulo que se lee en estas imágenes («ultra-baja latencia») es el texto antiguo. En la app ahora dice que miras la tele por HDMI y que los botones van por la red local.

---

## 🚀 Cómo funciona (el truco del «puente ciego»)

La PS5 solo acepta mandos con firma criptográfica de DualSense en juegos de PS5, pero **sí acepta mandos de PS4 a través de Uso a distancia (Remote Play)**. El problema habitual de Remote Play es el retardo del vídeo comprimido en el ordenador.

**DualBridge evita ese retardo de vídeo.** Tú miras la PS5 por HDMI. Lo que no desaparece es la latencia de los botones: van del mando al Mac y, desde ahí, por la red local hasta la PS5. El puente se monta en 4 pasos automáticos:

1. **Apaga el vídeo y el audio en el Mac** creando un perfil aislado `bridge` en `chiaki-ng` (`audio_video_disabled = 3`, 60 Hz, bitrate mínimo). La PS5 sigue sacando la imagen directa por HDMI al televisor, así que no ves el vídeo comprimido. Los inputs del mando recorren Mac → red local → PS5.
2. **Desactiva App Nap de macOS** (`NSAppSleepDisabled = YES`) y lanza el puente bajo `caffeinate -i -m -s` para que el sistema nunca duerma el temporizador de lectura del mando (4 ms) cuando la ventana está en negro o en segundo plano.
3. **Lee tu DualShock 4 en tiempo real** vía `IOKit` (en modo compartido, sin robarle el mando a `chiaki-ng`) para mostrar tus sticks, gatillos y botones vivos en la interfaz.
4. **Descubre automáticamente tu PS5 en red local** (UDP 9302), mide el ping en tiempo real con un gráfico sparkline y te avisa si tienes una VPN activa que pueda meter tirones.

---

## 🛠 Requisitos

- **Mac y PS5 en la misma red local.** El puente no sale a internet para los botones: van por la LAN.
- **Mac con macOS 13+.**
- **La release publicada es solo Apple Silicon (arm64).** En un Mac Intel hay que compilar desde el código (el `swiftc` del Mac genera el binario de esa máquina):

  ```bash
  git clone https://github.com/htsecurity/DualBridge.git
  cd DualBridge
  ./build.sh
  open dist/DualBridge.app
  ```

  Para compilar hacen falta las Command Line Tools (`xcode-select --install` si no tienes `swiftc`).
- **Uso a distancia activado en la PS5** (una sola vez):
  - *Ajustes → Sistema → Uso a distancia → Habilitar Uso a distancia*.
  - *(Recomendado)* Activa *Ocultar estado de conexión de Uso a distancia* para quitar el cartelito en la tele.
- **[chiaki-ng](https://github.com/streetpea/chiaki-ng)** instalado aparte en `/Applications/chiaki-ng.app`. Es un programa externo (licencia AGPL-3.0): DualBridge no lo incluye ni lo enlaza, lo lanza. La app en sí no usa bibliotecas de terceros, solo frameworks de Apple (SwiftUI, AppKit, IOKit).

  ```bash
  brew install --cask streetpea/streetpea/chiaki-ng
  ```

- Un mando **DualShock 4**. Por **cable USB** al Mac hay menos latencia de entrada que por Bluetooth. Con la PS5 por cable Ethernet baja también el tramo de red.
- **La release no está firmada con un certificado de desarrollador de Apple ni notarizada**, así que macOS la bloquea la primera vez que la abres. En **Ajustes del Sistema → Privacidad y seguridad** pulsa **Abrir igualmente** (en macOS en inglés: **System Settings → Privacy & Security → Open Anyway**).

  Si prefieres la terminal, sitúate en la carpeta del `.app` (después de descomprimir el zip) y quita la cuarentena:

  ```bash
  xattr -dr com.apple.quarantine DualBridge.app
  ```

  Un binario compilado en tu Mac con `./build.sh` no pasa por esa cuarentena de descarga.

---

## ⚡ Instalación

Descarga la release desde el botón de arriba (solo Apple Silicon), descomprime el zip y abre `DualBridge.app`. Si macOS la bloquea, sigue el paso de **Abrir igualmente** / `xattr` de [Requisitos](#requisitos).

Para compilar (también en Mac Intel):

```bash
git clone https://github.com/htsecurity/DualBridge.git
cd DualBridge
./build.sh
open dist/DualBridge.app
```

1. Enchufa tu mando de PS4 por USB al Mac.
2. Si es la primera vez, pulsa **Abrir asistente chiaki-ng** y registra tu PS5 (con tu cuenta PSN o el PIN de *Uso a distancia → Vincular dispositivo*).
3. Pulsa **Activar Puente**, mira tu televisor y a jugar.

### Consejos para bajar la latencia de los botones

Eso no la deja en cero: los botones siguen yendo Mac → red local → PS5. Sí se nota menos si:

- Conectas el **mando de PS4 por cable USB** al Mac.
- Activas el **Modo Juego** en el puerto HDMI de tu televisor (menos procesado de imagen en la tele).
- Conectas la PS5 por **cable Ethernet** al router (o WiFi 5/6 GHz cerca del router), el Mac también por cable si puedes, y pausas cualquier **VPN** mientras juegas.

---

## 🧪 CLI y autoprueba

El proyecto incluye también el modo CLI original en `mandops/` (el mismo puente ciego: chiaki-ng sin vídeo ni audio, jugando mirando la tele) y una autoprueba del decodificador HID (verificada contra `hid-playstation.c` del kernel de Linux):

```bash
./dist/DualBridge.app/Contents/MacOS/DualBridge --selftest
```

Detalle de comandos, registro de la consola y el resto de caminos: [`mandops/README.md`](mandops/README.md).

---

## ✨ Cómo se creó este proyecto

Este proyecto se ha creado con **[freevibe](https://github.com/htsecurity/freevibe)** usando **Gemini 4 Neon** por **menos de 5$ en costes de API** — desde la idea inicial hasta la app nativa en SwiftUI/IOKit y la documentación.

## 📄 Licencia

MIT — úsalo, modifícalo y compártelo libremente.

chiaki-ng no forma parte de este repositorio: se instala y se ejecuta aparte, con su propia licencia AGPL-3.0.
