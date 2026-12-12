# DualBridge

**Play PS5 games with a PS4 controller. Your Mac handles the controls while you watch your TV.**

[Español](README.md) · [Download for Apple Silicon](https://github.com/htsecurity/DualBridge/releases/latest) · [Source code](https://github.com/htsecurity/DualBridge)

My DualSense broke. I had a spare DualShock 4 in a drawer, so I built DualBridge entirely with **[freevibe](https://github.com/htsecurity/freevibe) and Gemini 4 Neon**. API usage cost me less than $5.

![DualBridge showing the connected controller and network latency](assets/dualbridge-connected.png)

## How it works

The Mac forwards controller input through chiaki-ng using PS Remote Play. Your PS5 sends picture and sound directly to your TV over HDMI. Input latency depends on your local network.

## Getting started

The prebuilt app is for Apple Silicon. On Intel Macs, [build from source](README.md#build). Install chiaki-ng separately. It is licensed under AGPL-3.0.

1. On macOS 13 or later, install [chiaki-ng](https://github.com/streetpea/chiaki-ng) in Applications and download DualBridge from the release link above.
2. Enable Remote Play under Settings → System on your PS5.
3. Connect the DualShock 4 to your Mac over USB. Open **Abrir asistente chiaki-ng** in DualBridge to register your console.
4. Choose **Activar Puente** and switch your TV to the PS5 HDMI input.

For a more consistent connection, use Ethernet on the PS5 and enable Game Mode on your TV.

[Build instructions in Spanish](README.md#build) · [Report an issue](https://github.com/htsecurity/DualBridge/issues) · MIT
