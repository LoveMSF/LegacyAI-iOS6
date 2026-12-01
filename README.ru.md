# AI Chat для iOS 6

Простой нативный чат-клиент для старых джейлбрейкнутых iPhone на **iOS 6**. Работает напрямую с **Claude**, **Nemotron (NVIDIA)** и **Gemini**, либо через свой небольшой сервер-прокси.

> Проект личный и неофициальный, никак не связан с Anthropic, NVIDIA или Google. Тестировался только на **iPhone 4S, iOS 6.1.3**.

<!-- Сюда можно добавить скриншоты:
![Чат](screenshots/chat.png)
![Настройки](screenshots/settings.png)
-->

## Возможности

- Три модели в одном окне: переключатель Claude / Nemotron / Gemini в шапке
- История переписки сохраняется между запусками, кнопка «Сброс» очищает её
- Прямые запросы к API без компьютера (ключи вводятся в приложении)
- Запасной режим через собственный сервер (`server.py`)
- Свои названия моделей и свой адрес для Claude (например, прокси-шлюз)
- Интерфейс в стиле iOS 6, только портретная ориентация

## Требования

- iPhone/iPad с **iOS 6.0 и выше** и **джейлбрейком** (приложение не подписано Apple)
- Процессор **armv7** (iPhone 3GS, 4, 4S и iPad 2 ведут себя одинаково; на 4S проверено, на остальных нет)
- Свои API-ключи: Anthropic (или совместимый шлюз), NVIDIA, Google AI
- Интернет по Wi-Fi или мобильной сети

## Установка

Скачай файл `com.local.aichat_*_iphoneos-arm.deb` из раздела **Releases**.

**Вариант 1: через файловый менеджер на телефоне.** Закинь `.deb` на телефон (Safari, Filza, iFile или SFTP), открой его и выбери «Установить». После установки при необходимости перезапусти SpringBoard.

**Вариант 2: через SSH с компьютера.** Нужен пакет OpenSSH из Cydia. Сразу смени пароли `root` и `mobile` с `alpine` на свои.

```bash
scp -O com.local.aichat_*_iphoneos-arm.deb root@IP_ТЕЛЕФОНА:/tmp/aichat.deb
ssh root@IP_ТЕЛЕФОНА "dpkg -i /tmp/aichat.deb && su mobile -c uicache"
```

Старый SSH на iOS 6 понимает только устаревшие алгоритмы. Если современный `ssh` отказывается подключаться, добавь в `~/.ssh/config`:

```
Host iphone
  HostName IP_ТЕЛЕФОНА
  User root
  HostKeyAlgorithms +ssh-rsa
  PubkeyAcceptedAlgorithms +ssh-rsa
  KexAlgorithms +diffie-hellman-group14-sha1
  Ciphers +aes128-cbc,aes256-cbc
```

## Настройка

Нажми **«Настр.»** в правом верхнем углу.

| Поле | Что вписать |
|---|---|
| Ключи API: Claude / Nemotron / Gemini | Твои ключи. Нужен только тот, которым пользуешься |
| Claude URL | Оставь пустым для `https://api.anthropic.com`, либо адрес своего шлюза |
| Сервер | **Оставь пустым для прямого режима.** Если заполнено, все запросы идут через этот адрес |
| Модели | Пустое поле означает значение по умолчанию |
| Проверять сертификаты | По умолчанию выключено (см. раздел «Безопасность») |

Значения по умолчанию для моделей: Claude `claude-sonnet-5-5`, Nemotron `nvidia/llama-3.3-nemotron-super-49b-v1`, Gemini `gemini-2.5-flash`. Список доступных моделей у каждого провайдера меняется, поэтому если приходит ошибка `404` или «model not found», впиши актуальное название из документации провайдера.

## Режим через сервер (необязательно)

Если прямое подключение по HTTPS на твоём устройстве не работает, можно запустить на компьютере `server.py` (Python 3, без сторонних библиотек). Он принимает простые HTTP-запросы от телефона и сам обращается к API.

```bash
export ANTHROPIC_API_KEY=...
export NVIDIA_API_KEY=...
export GOOGLE_API_KEY=...
# необязательно: ANTHROPIC_BASE_URL, ANTHROPIC_MODEL, NVIDIA_MODEL, GOOGLE_MODEL, PORT
python3 server.py
```

В приложении в поле «Сервер» укажи `http://IP_КОМПЬЮТЕРА:8000`. Телефон и компьютер должны быть в одной сети. На самом сервере нет пароля, поэтому не открывай его в интернет.

## Безопасность

- **Ключи хранятся на телефоне в открытом виде** (в настройках приложения, без шифрования). Используй ключи с ограниченными правами и лимитом расходов, не вставляй общие или основные ключи.
- У iOS 6 устаревшие корневые сертификаты, и современные сайты часто не проходят проверку. Поэтому по умолчанию проверка сертификатов **выключена**. Это означает, что при атаке в сети ключи теоретически можно перехватить. Если хочешь проверять, включи переключатель «Проверять сертификаты», но тогда подключение, скорее всего, не заработает.
- Если используешь чужой шлюз или прокси для Claude, оператор видит весь твой трафик и ключи.

## Известные ограничения

- Ответ приходит целиком, без печати по буквам. Таймаут запроса 300 секунд
- Нет форматирования Markdown и подсветки кода, текст показывается как есть
- Только портретная ориентация
- Без иконки (стандартная)
- Современный HTTPS на iOS 6 нестабилен: у части сервисов соединение может не устанавливаться, тогда используй режим через сервер

## Сборка из исходников

Проект собирается без Mac, через [Theos](https://theos.dev) на Linux или WSL.

1. Установи Theos и iOS toolchain для Linux по [инструкции Theos](https://theos.dev/docs/installation-linux). Положи iOS SDK **10.3** в `$THEOS/sdks` (SDK 9.3 из репозитория theos/sdks не подходит: в нём нет части системных библиотек).
2. Собери:

```bash
make clean
make package
```

Готовый пакет появится в папке `packages/`.

Заметки по сборке:
- Цель: `armv7`, минимальная версия iOS 6.0 (см. `Makefile`).
- В `Makefile` добавлен флаг `-Wl,-undefined,dynamic_lookup`: в заглушках SDK нет символа `objc_msgSend_stret` для armv7, а на самом устройстве он есть.
- Код использует только API, доступные на iOS 6 (например, нет `keyboardDismissMode` из iOS 7).
- Предупреждения линковщика про «iOS Simulator» и «clock skew» можно игнорировать.

## Структура проекта

```
main.m, AppDelegate.*              запуск приложения
ChatViewController.*               экран чата
SettingsViewController.*           экран настроек
APIClient.*                        запросы к Claude, Nemotron, Gemini и к server.py
Resources/Info.plist, control, Makefile
server.py                          необязательный прокси-сервер
```

## Лицензия

Укажи здесь лицензию (например, MIT) и добавь файл `LICENSE`.

---

## English summary

A small native chat client for jailbroken devices on **iOS 6** (armv7, tested on iPhone 4S / 6.1.3). It talks directly to Claude, NVIDIA Nemotron and Gemini APIs, or through an optional Python proxy (`server.py`). Install the `.deb` from Releases (`dpkg -i`), open **«Настр.»** (Settings), enter your API keys, and leave the **«Сервер»** field empty for direct mode. API keys are stored unencrypted on the device, and certificate verification is off by default because iOS 6 lacks modern root certificates. Built with Theos on Linux (no Mac needed).
