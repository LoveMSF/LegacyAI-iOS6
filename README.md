# AI Chat for iOS 6

A small native chat client for jailbroken devices running **iOS 6**. It talks directly to **Claude**, **NVIDIA Nemotron**, **Gemini** and **OpenRouter** (with a built-in browser for all OpenRouter models, free and paid), or through an optional self-hosted proxy server.

> This is a personal, unofficial project. It is not affiliated with Anthropic, NVIDIA, Google or OpenRouter. Tested only on an **iPhone 4S running iOS 6.1.3**.
>
> Русская версия: [README.ru.md](README.ru.md)

<!-- Add screenshots here:
![Chat](screenshots/chat.png)
![OpenRouter models](screenshots/models.png)
![Settings](screenshots/settings.png)
-->

## Features

- **Four providers** in one app. Tap the model button in the title bar (for example "Claude ▼") and pick Claude, Nemotron, Gemini or OpenRouter from the sheet that slides up
- **OpenRouter model browser:** choosing OpenRouter opens a list of *all* OpenRouter models, loaded live from the OpenRouter catalog, with **Free** and **Paid** tabs, model counts, search, and prices per 1M tokens for paid models
- Works out of the box with a free model (`meta-llama/llama-3.3-70b-instruct:free`): you only need a free OpenRouter key, no card
- Direct API requests with no computer needed (keys are entered in the app)
- Fallback mode through your own server (`server.py`)
- Custom base URL for Claude (for a gateway or proxy) and custom model names
- Conversation history is saved between launches; the "Сброс" (Reset) button clears it
- The keyboard hides when you scroll the conversation or tap an empty area
- iOS 6 style interface, portrait orientation only

> **Note:** the app interface is in Russian. Button and field names below are given in both languages.

## Requirements

- An iPhone/iPad on **iOS 6.0 or later** with a **jailbreak** (the app is not signed by Apple)
- An **armv7** device (tested only on iPhone 4S)
- At least one API key: Anthropic (or a compatible gateway), NVIDIA, Google AI or OpenRouter
- An internet connection over Wi-Fi or cellular

## Installation

Download `com.local.aichat_*_iphoneos-arm.deb` from the **Releases** page.

**Option 1: on the device.** Copy the `.deb` to the phone (Safari, Filza, iFile or SFTP), open it and choose "Install". Respring afterwards if the icon does not appear.

**Option 2: over SSH from a computer.** This needs the OpenSSH package from Cydia. Change the `root` and `mobile` passwords from the default `alpine` immediately.

```bash
scp -O com.local.aichat_*_iphoneos-arm.deb root@PHONE_IP:/tmp/aichat.deb
ssh root@PHONE_IP "dpkg -i /tmp/aichat.deb && su mobile -c uicache"
```

The SSH server on iOS 6 only supports legacy algorithms. If a modern `ssh` client refuses to connect, add this to `~/.ssh/config`:

```
Host iphone
  HostName PHONE_IP
  User root
  HostKeyAlgorithms +ssh-rsa
  PubkeyAcceptedAlgorithms +ssh-rsa
  KexAlgorithms +diffie-hellman-group14-sha1
  Ciphers +aes128-cbc,aes256-cbc
```

## Setup

Tap **"Настр." (Settings)** in the top right corner.

| Field | What to enter |
|---|---|
| Ключи API (API keys): Claude / Nemotron / Gemini | Your keys. You only need the one you use |
| OpenRouter: Ключ (Key) | A free key from [openrouter.ai/keys](https://openrouter.ai/keys). No card needed for free models |
| OpenRouter: Модель (Model) | Optional. Normally you pick the model from the list instead. Empty means `meta-llama/llama-3.3-70b-instruct:free` |
| Claude URL | Leave empty for `https://api.anthropic.com`, or enter your gateway address. The app adds `https://` if it is missing |
| Сервер (Server) | **Leave empty for direct mode.** If filled in, all requests go through this address |
| Модели (Models) | Model names for Claude, Nemotron and Gemini. Empty means the default |
| Проверять сертификаты (Verify certificates) | Off by default (see "Security") |

Default models: Claude `claude-sonnet-5-5`, Nemotron `nvidia/llama-3.3-nemotron-super-49b-v1`, Gemini `gemini-2.5-flash`. Each provider's model list changes over time, so if you get a `404` or "model not found" error, enter a current model name from the provider's documentation.

### Choosing an OpenRouter model

1. Get a free key at openrouter.ai and paste it into Settings.
2. Tap the model button in the title bar and choose **OpenRouter**.
3. Pick the **Free** or **Paid** tab, search if needed, and tap a model. A checkmark shows the current one.

Free models are rate-limited. Paid models are billed against your OpenRouter balance, so top it up first. Dynamic routers such as `openrouter/auto` have no fixed price and appear under Paid.

## Server mode (optional)

If direct HTTPS does not work on your device, you can run `server.py` on a computer (Python 3, no third-party libraries). It accepts plain HTTP requests from the phone and calls the APIs itself.

```bash
export ANTHROPIC_API_KEY=...
export NVIDIA_API_KEY=...
export GOOGLE_API_KEY=...
export OPENROUTER_API_KEY=...
# optional: ANTHROPIC_BASE_URL, ANTHROPIC_MODEL, NVIDIA_MODEL, GOOGLE_MODEL, OPENROUTER_MODEL, PORT
python3 server.py
```

In the app, set the "Сервер" field to `http://COMPUTER_IP:8000`. The phone and the computer must be on the same network. The server has no password, so do not expose it to the internet. In server mode the OpenRouter model comes from the server's `OPENROUTER_MODEL`, not from the list in the app (the list itself is still loaded directly from openrouter.ai).

## Security

- **API keys are stored on the device in plain text** (in the app's preferences, unencrypted). Use keys with limited permissions and a spending cap; do not paste a main or shared key.
- iOS 6 ships with outdated root certificates, so modern sites often fail verification. For this reason certificate verification is **off by default**. This means that, in theory, keys could be intercepted by an attacker on the network. You can turn on "Проверять сертификаты", but the connection will most likely stop working.
- If you use a third-party gateway or proxy for Claude, its operator can see all of your traffic and keys.

## Troubleshooting

| Message | Likely cause |
|---|---|
| `HTTP 401` | The key is wrong, incomplete (extra space) or disabled |
| `HTTP 404` / "model not found" | The model name is not available to your key. Pick another |
| `HTTP 429` | Rate limit, common with free OpenRouter models. Wait or choose another model |
| "A server with the specified hostname could not be found" | The base URL is wrong or a temporary tunnel address has expired. Get a new one |
| "Не JSON (HTTP 200, type=text/html …)" | The address points to a web page, not an API (for example a typo in Claude URL). The message shows the start of what was received |
| "Не удалось загрузить список" (model list) | No connection to `openrouter.ai`. Check the network and tap the refresh button |

## Known limitations

- Replies arrive all at once, not streamed. The request timeout is 300 seconds
- No Markdown rendering or code highlighting; text is shown as is
- Portrait orientation only; default icon
- Free OpenRouter models are rate-limited and the list of free models changes over time
- Modern HTTPS is unreliable on iOS 6: with some services the connection may fail. In that case use server mode
- The model list is cached in memory for the session; use the refresh button to update it

## Building from source

The project builds without a Mac, using [Theos](https://theos.dev) on Linux or WSL.

1. Install Theos and the iOS toolchain for Linux following the [Theos instructions](https://theos.dev/docs/installation-linux). Put the iOS **10.3** SDK in `$THEOS/sdks` (the 9.3 SDK from the theos/sdks repository does not work: it lacks some system libraries).
2. Build:

```bash
make clean
make package FINALPACKAGE=1
```

The package appears in the `packages/` folder. Delete older `.deb` files there before copying with `scp`.

Build notes:
- Target: `armv7`, minimum iOS version 6.0 (see the `Makefile`).
- The `Makefile` adds `-Wl,-undefined,dynamic_lookup`: the SDK stubs lack the `objc_msgSend_stret` symbol for armv7, while the real device provides it.
- The code only uses APIs available on iOS 6 (for example, no `keyboardDismissMode` or object subscripting, which need iOS 7).
- Requests ask for uncompressed responses (`Accept-Encoding: identity`) because some proxies return data the old networking stack cannot decode.
- Linker warnings about "iOS Simulator" and "clock skew" can be ignored.

## Project structure

```
main.m, AppDelegate.*              app entry point
ChatViewController.*               chat screen and model picker
ModelListViewController.*          OpenRouter model browser (Free / Paid, search)
SettingsViewController.*           settings screen
APIClient.*                        requests to all providers, server mode, model catalog
Resources/Info.plist, control, Makefile
server.py                          optional proxy server
```

## License

Add your license here (for example, MIT) and include a `LICENSE` file.
