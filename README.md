<div align="center">

<img src="assets/icon_1024.png" width="128" height="128" alt="DualBridge Logo" />

# ⚡ DualBridge

**Usa tu mando antiguo de PS4 (DualShock 4) en juegos de PS5 a través de tu Mac — mirando directamente tu televisor y con ultra-baja latencia.**

[![Descargar v1.0.0](https://img.shields.io/badge/Descargar-v1.0.0%20macOS-16F29E?style=for-the-badge&logo=apple&logoColor=000000)](https://github.com/htsecurity/DualBridge/releases/latest)
[![macOS 13+](https://img.shields.io/badge/macOS-13%2B%20SwiftUI-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](#instalación-en-30-segundos)
[![Built with freevibe](https://img.shields.io/badge/Built%20with-freevibe%20%2B%20Gemini%204%20Neon-8F4DFF?style=for-the-badge)](#cómo-se-creó-este-proyecto)
[![API Cost < $5](https://img.shields.io/badge/Coste%20API-%3C%205%24-FF477A?style=for-the-badge)](#cómo-se-creó-este-proyecto)

</div>

---

## 🎮 La historia detrás de DualBridge

Se me rompió el mando de la PS5, no tenía un repuesto y hoy en día un DualSense nuevo está carísimo. Tenía por casa mis antiguos mandos de PS4 cogiendo polvo y pensé:

> *«¿Habrá alguna manera de poder seguir jugando a la PS5 aunque tenga el mando roto?»*

En la consola directamente Sony bloquea el DualShock 4 en juegos nativos de PS5. Así que monté **DualBridge**: una app nativa para macOS que convierte tu Mac en un **puente ciego de ultra-baja latencia** entre tu mando de PS4 y tu PS5. Tú sigues mirando la tele conectada por HDMI a la consola (0 ms de retraso de vídeo) y el Mac solo hace de túnel limpio para tus botones.

**Gracias a esto he podido volver a jugar al GTA VI sin tener que pasar por caja a por otro DualSense.**

---

## 📸 Capturas

### Puente conectado (jugando mirando la tele)
![DualBridge Conectado](assets/dualbridge-connected.png)

### Pantalla principal (listo para activar el puente)
![DualBridge Listo](assets/dualbridge-ready.png)

---

## 🚀 Cómo funciona (el truco del «puente ciego»)

La PS5 solo acepta mandos con firma criptográfica de DualSense en juegos de PS5, pero **sí acepta mandos de PS4 a través de Remote Play**. El problema habitual de Remote Play es el delay del vídeo comprimido en el ordenador.

**DualBridge elimina ese problema en 4 pasos automáticos:**

1. **Apaga el vídeo y el audio en el Mac** creando un perfil aislado `bridge` en `chiaki-ng` (`audio_video_disabled = 3`, 60 Hz, bitrate mínimo). La PS5 sigue sacando la imagen directa por HDMI a tu televisor con 0 ms de retardo.
2. **Desactiva App Nap de macOS** (`NSAppSleepDisabled = YES`) y lanza el puente bajo `caffeinate -i -m -s` para que el sistema nunca duerma el temporizador de lectura del mando (4 ms) cuando la ventana está en negro o en segundo plano.
3. **Lee tu DualShock 4 en tiempo real** vía `IOKit` (en modo compartido, sin robarle el mando a `chiaki-ng`) para mostrar tus sticks, gatillos y botones vivos en la interfaz.
4. **Descubre automáticamente tu PS5 en red local** (UDP 9302), mide el ping en tiempo real con un gráfico sparkline y te avisa si tienes una VPN activa que pueda meter tirones.

---

## 🛠 Requisitos

- **Mac con macOS 13+** y Command Line Tools (`xcode-select --install` si no tienes `swiftc`).
- **[chiaki-ng](https://github.com/streetpea/chiaki-ng)** instalado en `/Applications/chiaki-ng.app`:
  ```bash
  brew install --cask streetpea/streetpea/chiaki-ng
  ```
- Un mando **DualShock 4** (recomendado por **cable USB** al Mac para cero retardo de Bluetooth).
- En tu PS5 (una sola vez):
  - *Ajustes → Sistema → Uso a distancia → Habilitar Uso a distancia*.
  - *(Recomendado)* Activa *Ocultar estado de conexión de Uso a distancia* para quitar el cartelito en la tele.

---

## ⚡ Instalación en 30 segundos

```bash
git clone https://github.com/htsecurity/DualBridge.git
cd DualBridge
./build.sh
open dist/DualBridge.app
```

1. Enchufa tu mando de PS4 por USB al Mac.
2. Si es la primera vez, pulsa **Abrir asistente chiaki-ng** y registra tu PS5 (con tu cuenta PSN o el PIN de *Uso a distancia → Vincular dispositivo*).
3. Pulsa **Activar Puente**, mira tu televisor y a jugar.

### Consejos para lograr delay casi imperceptible
- Conecta el **mando de PS4 por cable USB** al Mac.
- Activa el **Modo Juego** en el puerto HDMI de tu televisor.
- Si puedes, conecta la PS5 por **cable Ethernet** al router (o WiFi 5/6 GHz cerca del router) y pausa cualquier **VPN** mientras juegas.

---

## 🧪 CLI y autoprueba

El proyecto incluye también el modo CLI original en `mandops/` y una autoprueba del decodificador HID (verificada contra `hid-playstation.c` del kernel de Linux):

```bash
./dist/DualBridge.app/Contents/MacOS/DualBridge --selftest
```

---

## ✨ Cómo se creó este proyecto

Este proyecto se ha creado con **[freevibe](https://github.com/freevibe)** usando **Gemini 4 Neon** por **menos de 5$ en costes de API** — desde la idea inicial hasta la app nativa en SwiftUI/IOKit, la optimización de baja latencia y la documentación.

## 📄 Licencia

MIT — úsalo, modifícalo y compártelo libremente.
