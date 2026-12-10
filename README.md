# Sigmārium

**0.1.0** is the first public release under the Sigmārium name.

**See what’s left across Codex, Claude, and Antigravity in one macOS menu bar panel.**

[Try the interactive demo](https://artemhobotun.github.io/Sigmarium/#demo) · [Install](#install-from-source) · [Releases](https://github.com/artemhobotun/Sigmarium/releases) · [Русский](docs/README.ru.md)

[![macOS build](https://github.com/artemhobotun/Sigmarium/actions/workflows/ci.yml/badge.svg)](https://github.com/artemhobotun/Sigmarium/actions/workflows/ci.yml) · macOS 14+ · [MIT](LICENSE)

[![Sigmārium landing page with the interactive quota panel](docs/assets/social-preview.png)](https://artemhobotun.github.io/Sigmarium/)

- Compare remaining quota and reset times across accounts, including separate Codex Personal and Business workspaces.
- Arrange cards in one, two, or three columns, group accounts into stacks, and adjust the theme, tint, icons, and glass.
- Inspect account and project usage over time with local estimates based on API rates.

## Install with an AI assistant

Give an assistant with Terminal access on your Mac the repository link and this prompt:

> Install Sigmarium from https://github.com/artemhobotun/Sigmarium by following AGENTS.md. Set up CodexBar if needed, open the sign-in screens for the providers I choose, and verify that my usage limits appear. Ask me to take over when sign-in or an installation confirmation is required.

The assistant can install, build, and check the app. You choose your accounts and confirm sign-in in the provider's official interface.

## Install from source

**Requirements** — macOS 14 or newer, Xcode Command Line Tools, and CodexBar. The installer uses Homebrew to install CodexBar when it is missing. [CodexBar installation options](https://github.com/steipete/CodexBar#install)

~~~sh
git clone https://github.com/artemhobotun/Sigmarium.git
cd Sigmarium
./bin/install
~~~

Select the **Σ** icon in your menu bar. Select it again or click outside the panel to close it.

For a new version, open the Sigmarium menu and select **Check for Updates**, then **Install and Restart** when an update is available. Sigmarium builds the stable GitHub release on your Mac and keeps a backup of the previous build. To migrate an older installation to `Sigmarium.app`, quit the installed app and run `./bin/install --update` from this repository. The installer saves the old bundle and retains your preferences.

<details>
<summary>Быстрая установка на русском</summary>

Передай своему ИИ ссылку на этот репозиторий и инструкцию «Установи Sigmarium по AGENTS.md. Поставь CodexBar, открой нужные окна входа и проверь лимиты». Нужен Mac с macOS 14 или новее. Аккаунты выбираешь и подтверждаешь сам.

[Полная инструкция на русском](docs/README.ru.md)

</details>

## Connect your accounts

Open **CodexBar → Settings → Providers**. Enable the services you use and select a signed-in source for each one.

| Provider | Where to sign in |
| --- | --- |
| Codex | Run the official Codex CLI's `codex login` or configure a supported Codex source in CodexBar. [Codex setup](https://github.com/steipete/CodexBar/blob/main/docs/codex.md) |
| Claude | Sign in to Claude Code or select another supported Claude source. [Claude setup](https://github.com/steipete/CodexBar/blob/main/docs/claude.md) |
| Antigravity | Sign in to Google from the Antigravity app or run `agy` from [Antigravity CLI](https://antigravity.google/product/antigravity-cli) and sign in there. Check that CodexBar can read the quota. [Antigravity setup](https://github.com/steipete/CodexBar/blob/main/docs/antigravity.md) |

After signing in, select **Refresh** in Sigmarium. Run `./bin/check` to confirm that quotas are available. You can check specific services with `./bin/check codex claude`.

### Separate Codex Personal and Business quotas

To track more than one workspace for the same sign-in, use separate profiles in the official Codex CLI. Choose the workspace indicated below when signing in.

~~~sh
install -d -m 700 ~/.codex-personal ~/.codex-business
env CODEX_HOME="$HOME/.codex-personal" codex -c 'cli_auth_credentials_store="file"' login
env CODEX_HOME="$HOME/.codex-business" codex -c 'cli_auth_credentials_store="file"' login
./bin/codex-workspace codex-personal-main --home ~/.codex-personal --kind personal --label Personal
./bin/codex-workspace codex-business-main --home ~/.codex-business --kind business --label Business
./bin/check codex
~~~

After you register a profile, the Codex section displays the registered profiles. Register each Codex account you want to keep visible. For a second member of the same Business workspace, sign in to that workspace in another profile and add `--same-workspace-as codex-business-main` when registering it. Claude and Antigravity still use CodexBar.

## Arrange your tiles

Select **Arrange** or press and hold a tile. Choose one, two, or three columns, then drag the tiles into place. Click a tile's icon to preview the service icon in different colors. Expand **Other symbols** to pick another symbol or use an image from your Mac. **Done** saves your layout on this Mac. Select **Reset order** to restore the default order while keeping your icons.

While arranging, open the settings gear to set tile motion to follow macOS, stay on, or stay off.

Sigmarium uses icons from the installed apps when available and provides built-in symbols for other setups.

Sigmarium matches these preferences to each account when the quota source identifies it, and to its provider slot otherwise.

## How it works

Sigmarium reads quota measurements from the local CodexBar CLI and, for registered Codex workspaces, from the official Codex CLI. It converts used percentages into remaining percentages and shows the reset times provided by each service. When data is unavailable or stale, the panel marks that state. For Antigravity, additional model families appear when CodexBar returns measured limits for them. A star identifies the account currently signed in to Antigravity on this Mac. Other accounts can still display quotas through CodexBar.

The service tiles use bundled Claude, Codex, and [Antigravity product icons](https://antigravity.google/press/). The marks identify their respective services.

Provider sign-in stays with CodexBar and the provider's own tools. Sigmarium sends no prompts to models. Account emails that a provider returns can appear in local tooltips. The quota cache and terminal diagnostics omit those addresses.

API costs are local estimates based on available conversation usage logs and the bundled prices. The costs-by-project view uses local project names. Quota windows and estimated costs describe different measurements.

The indicator reports whether your displayed quotas are current. The refresh button sits beside the time of the latest measurement.

## Development and support

- Run the tests with `python3 -m unittest discover -s app/tests`.
- Build a separate app with `./bin/build "/path/to/Sigmarium.app"`.
- Read [Contributing](.github/CONTRIBUTING.md) or [open an issue](https://github.com/artemhobotun/Sigmarium/issues/new/choose) for help.
- Send security reports through [GitHub's private reporting form](https://github.com/artemhobotun/Sigmarium/security/advisories/new). See the [security policy](.github/SECURITY.md).

Sigmarium is available under the [MIT License](LICENSE). CodexBar is a separately installed dependency with its own [MIT license](https://github.com/steipete/CodexBar/blob/main/LICENSE).
