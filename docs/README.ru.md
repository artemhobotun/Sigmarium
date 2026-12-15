# Sigmārium

**0.1.0** — первый публичный релиз Sigmārium и начало новой истории версий.

[English](../README.md) · [Сайт](https://artemhobotun.github.io/Sigmarium/) · [Релизы](https://github.com/artemhobotun/Sigmarium/releases)

Панель лимитов **Codex, Claude и Antigravity** в строке меню macOS. Показывает остаток в процентах и время сброса доступных окон. Дополнительные аккаунты Antigravity отображаются из отдельных CLI-профилей.

![Панель Sigmarium с демонстрационными квотами](demo.png)

## Установка через ИИ

Скинь своему ИИ ссылку на репозиторий и отправь это сообщение.

> Установи Sigmarium с https://github.com/artemhobotun/Sigmarium по AGENTS.md. Поставь CodexBar, если его нет, открой окна входа для нужных сервисов и проверь, что появились лимиты. Позови меня, когда нужно выбрать аккаунт или подтвердить установку.

ИИ нужен доступ к Терминалу на твоём Mac. Вход в сервисы подтверждаешь сам в их официальных интерфейсах.

## Установка вручную

Нужны macOS 14 или новее, Xcode Command Line Tools и CodexBar. Установщик ставит CodexBar через Homebrew, если его ещё нет. [Варианты установки CodexBar](https://github.com/steipete/CodexBar#install)

~~~sh
git clone https://github.com/artemhobotun/Sigmarium.git
cd Sigmarium
./bin/install
~~~

Нажми значок **Σ** в верхней строке меню. Повторный клик по нему или клик снаружи закрывает панель.

В меню Sigmarium выбери **«Проверить обновления…»**, затем установи найденную версию. Приложение соберёт стабильный релиз с GitHub на твоём Mac и сохранит резервную копию. Чтобы перенести прежнюю установку в `Sigmarium.app`, закрой установленное приложение и запусти `./bin/install --update` из этого репозитория. Установщик сохранит прежний пакет и настройки.

### Переход с AI Pulse

`./bin/install` находит AI Pulse с тем же идентификатором и обновляет его на месте. Sigmarium сохраняет идентификатор `com.github.artemhobotun.ai-pulse`, поэтому плитки, их порядок и оформление переходят как есть. Настройки не трогай: не запускай `defaults delete` для этого идентификатора и не удаляй `~/Library/Preferences/com.github.artemhobotun.ai-pulse.plist`.

Когда Sigmarium показывает квоты, можно удалить то, что осталось после переезда:

- `~/Library/Application Support/AI Pulse/Backups` — сборки, которые AI Pulse сохранял при своих обновлениях;
- `~/Library/Application Support/Sigmarium/Backups` — AI Pulse, сохранённый при переезде, и прежние сборки Sigmarium. Самую новую папку стоит оставить, если может понадобиться откат.

## Подключение аккаунтов

В **CodexBar → Settings → Providers** включи нужные сервисы.

- **Codex.** Войди через официальный Codex CLI командой `codex login` или выбери поддерживаемый источник в CodexBar. [Источники Codex](https://github.com/steipete/CodexBar/blob/main/docs/codex.md)
- **Claude.** Войди в Claude Code или выбери другой поддерживаемый источник. CodexBar читает квоты Claude Code через команду `claude`, поэтому она должна запускаться в Терминале. [Источники Claude](https://github.com/steipete/CodexBar/blob/main/docs/claude.md)
- **Antigravity.** Установи [Antigravity CLI](https://antigravity.google/product/antigravity-cli) 1.5.22 или новее, запусти `agy` и войди в Google. Одного настольного приложения мало: CodexBar читает квоты Antigravity через `agy`. Подходит CodexBar 0.85.0 и новее, Sigmarium проверен на 0.87.0. [Источники Antigravity](https://github.com/steipete/CodexBar/blob/main/docs/antigravity.md)

После входа нажми «Обновить» в Sigmarium. Команда `./bin/check` проверит квоты из Терминала. Список аргументов позволяет выбрать сервисы, например `./bin/check codex claude`. Если квоты нет, плитка и `./bin/check` называют причину и способ исправить, например ссылку `claude` на удалённую версию или отсутствующий `agy`.

### Личная и бизнес-области Codex

Для одной почты с двумя рабочими областями создай отдельные профили официального Codex CLI. При первом входе выбери Personal, при втором выбери Business.

~~~sh
install -d -m 700 ~/.codex-personal ~/.codex-business
env CODEX_HOME="$HOME/.codex-personal" codex -c 'cli_auth_credentials_store="file"' login
env CODEX_HOME="$HOME/.codex-business" codex -c 'cli_auth_credentials_store="file"' login
./bin/codex-workspace codex-personal-main --home ~/.codex-personal --kind personal --label 'Личный'
./bin/codex-workspace codex-business-main --home ~/.codex-business --kind business --label Business
./bin/check codex
~~~

После первой регистрации в разделе Codex отображаются зарегистрированные профили. Добавь каждый Codex-аккаунт, который хочешь видеть. Для второго участника той же области Business при регистрации добавь `--same-workspace-as codex-business-main`. Квоты Claude продолжает читать CodexBar.

### Отдельные аккаунты Antigravity

Включи Antigravity в CodexBar. Из папки Sigmarium запусти `./bin/agy-login` для нового профиля или `./bin/agy-login agy-2` для повторного входа. Выбери нужный Google-аккаунт, выполни `/quit` в CLI и обнови Sigmarium. Существующие профили из `~/.agy-profiles` появляются автоматически.

Sigmarium получает результат `agy usage --json` через CodexBar отдельно для каждого профиля. Если профилей ещё нет, панель показывает квоту активного входа CLI. Проверить показания можно командой `./bin/check antigravity`.

Плитки профилей пронумерованы. Чтобы подписать профиль именем, запиши его в файл `.label`, например `printf 'Slava\n' > ~/.agy-profiles/agy-2/.label`. Подписи плиток показываются ровно так, как ты их задал.

### Кредиты Lovable

Один раз выполни `./bin/lovable login`, и появится плитка Lovable. Sigmarium получает свой доступ к Lovable только на чтение (`workspaces:read projects:read`) и не может тратить кредиты. Плитка показывает дневные кредиты на сегодня и примерный баланс. Lovable отдаёт расход, а не остаток, поэтому задай точку отсчёта с экрана **Settings → Plans & credit usage**: `./bin/lovable set-balance 120`. Дальше Sigmarium вычитает расход сверх дневных кредитов. Убрать доступ: `./bin/lovable logout`.

## Настройка плиток

Нажми «Упорядочить» или удерживай плитку. Выбери один, два или три столбца и перетащи плитки. Нажми на значок, чтобы выбрать цвет родной иконки. В разделе «Другие символы» можно выбрать другой символ или файл с Мака. Кнопка «Готово» сохраняет раскладку на этом Mac. Команда «Сбросить порядок плиток» возвращает исходный порядок и сохраняет выбранные значки.

В режиме раскладки открой настройки через шестерёнку. Покачивание плиток можно включить, выключить или настроить «Как в macOS».

Sigmarium берёт родные значки из установленных приложений. Если приложения нет, показывает встроенный символ.

Если источник возвращает идентификатор аккаунта, настройки следуют за аккаунтом. Для анонимных подключений они привязаны к позиции этого подключения у провайдера.

## Данные и помощь

Sigmarium читает квоты через локальный CodexBar CLI, а для зарегистрированных рабочих областей Codex использует официальный Codex CLI. Почта аккаунта может отображаться в подсказке при наведении. Кэш квот и диагностика не содержат адресов аккаунтов.

Звёздочка у Antigravity появляется, когда удаётся подтвердить вход в настольное приложение. Квоты CLI доступны независимо от этого входа.

Цветная точка показывает состояние лимитов. Кнопка рядом со временем последнего замера обновляет квоты.

[Сообщить об ошибке](https://github.com/artemhobotun/Sigmarium/issues/new/choose) · [Безопасность](../.github/SECURITY.md) · [Лицензия MIT](../LICENSE)
