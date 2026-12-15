<h1 align="center">Σ Sigmārium</h1>

<p align="center">
  <a href="https://github.com/artemhobotun/Sigmarium">
    <img src="docs/assets/social-preview.png" width="960" alt="Sigmārium. All AI Quotas in your Mac menu bar. github.com/artemhobotun/Sigmarium">
  </a>
</p>

<p align="center">
  <a href="https://artemhobotun.github.io/Sigmarium/"><strong>Open Website</strong></a> ·
  <a href="#install-from-source"><strong>Install</strong></a> ·
  <a href="https://github.com/artemhobotun/Sigmarium/releases/latest"><strong>Releases</strong></a>
</p>

<p align="center">
  <a href="https://github.com/artemhobotun/Sigmarium"><img alt="GitHub — artemhobotun" src="https://img.shields.io/badge/GitHub-artemhobotun-303639?style=flat-square&amp;logo=github"></a>
  <a href="https://github.com/steipete/CodexBar"><img alt="Powered by CodexBar" src="https://img.shields.io/badge/Powered%20by-CodexBar-34664f?style=flat-square"></a>
  <a href="#install-from-source"><img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-303639?style=flat-square"></a>
  <a href="https://github.com/artemhobotun/Sigmarium/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/artemhobotun/Sigmarium?style=flat-square&amp;label=Release&amp;color=34664f"></a>
  <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/badge/License-MIT-303639?style=flat-square"></a>
</p>

## Install from source

**Requirements** — macOS 14 or newer, Xcode Command Line Tools, and CodexBar. The installer uses Homebrew to install CodexBar when it is missing. [CodexBar installation options](https://github.com/steipete/CodexBar#install)

~~~sh
git clone https://github.com/artemhobotun/Sigmarium.git
cd Sigmarium
./bin/install
~~~

Select **Σ** in the menu bar to open Sigmārium.

For a new version, open the Sigmarium menu and select **Check for Updates**, then **Install and Restart** when an update is available. Sigmarium builds the stable GitHub release on your Mac and keeps a backup of the previous build. To migrate an older installation to `Sigmarium.app`, quit the installed app and run `./bin/install --update` from this repository. The installer saves the old bundle and retains your preferences.

<details>
<summary>Moving from AI Pulse</summary>

`./bin/install` finds an AI Pulse app with the same bundle ID and updates it in place. Sigmarium keeps the bundle ID `com.github.artemhobotun.ai-pulse`, so your tiles, order and appearance carry over. Keep its preferences: do not run `defaults delete` for that ID or remove `~/Library/Preferences/com.github.artemhobotun.ai-pulse.plist`.

Once Sigmarium shows your quotas, you can delete what the move left behind:

- `~/Library/Application Support/AI Pulse/Backups`: builds that AI Pulse saved during its own updates.
- `~/Library/Application Support/Sigmarium/Backups`: the AI Pulse app saved during the move and earlier Sigmarium builds. Keep the newest folder if you may want to roll back.

</details>

<details>
<summary>Install with an assistant</summary>

Give an assistant with Terminal access on your Mac this prompt.

> Install Sigmarium from https://github.com/artemhobotun/Sigmarium by following AGENTS.md. Set up CodexBar if needed, open the sign-in screens for the providers I choose, and verify that my usage limits appear. Ask me to take over when sign-in or an installation confirmation is required.

The assistant can install, build, and check the app. You choose your accounts and confirm sign-in in the provider's official interface.

</details>

<details>
<summary>Connect and configure accounts</summary>

Open **CodexBar → Settings → Providers**. Enable the services you use and select a signed-in source for each one.

| Provider | Where to sign in |
| --- | --- |
| Codex | Run the official Codex CLI's `codex login` or configure a supported Codex source in CodexBar. [Codex setup](https://github.com/steipete/CodexBar/blob/main/docs/codex.md) |
| Claude | Sign in to Claude Code or select another supported Claude source. CodexBar reads Claude Code quotas through the `claude` command, so `claude` has to run in Terminal. [Claude setup](https://github.com/steipete/CodexBar/blob/main/docs/claude.md) |
| Antigravity | Install [Antigravity CLI](https://antigravity.google/product/antigravity-cli) 1.5.22 or later and sign in by running `agy` once. The desktop app alone is not enough: CodexBar reads Antigravity quotas through `agy`. CodexBar 0.85.0 and later work; Sigmarium is tested with 0.87.0. [Antigravity setup](https://github.com/steipete/CodexBar/blob/main/docs/antigravity.md) |

After signing in, select **Refresh** in Sigmarium. Run `./bin/check` to confirm that quotas are available. You can check specific services with `./bin/check codex claude`. When a quota is missing, the tile and `./bin/check` name the reason and the fix, for example a `claude` link that points to a removed version or a missing `agy`.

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

After you register a profile, the Codex section displays the registered profiles. Register each Codex account you want to keep visible. For a second member of the same Business workspace, sign in to that workspace in another profile and add `--same-workspace-as codex-business-main` when registering it. Claude continues to use CodexBar.

### Separate Antigravity accounts

Enable Antigravity in CodexBar. From the Sigmarium checkout, run `./bin/agy-login` for each additional Google account or `./bin/agy-login agy-2` to sign into an existing profile again. Choose the account in Google’s sign-in page, run `/quit` in Antigravity CLI after signing in, and refresh Sigmarium. Existing profiles in `~/.agy-profiles` appear automatically.

Sigmarium reads `agy usage --json` through CodexBar for each profile. Without registered profiles, it uses the active CLI sign-in. You can verify the readings with `./bin/check antigravity`.

Profile tiles are numbered. To name one, write the name to its `.label` file, for example `printf 'Slava\n' > ~/.agy-profiles/agy-2/.label`. Tile subtitles show account names exactly as you set them.

### Lovable credits

Run `./bin/lovable login` once to add a Lovable tile. Sigmarium registers its own read-only Lovable access (`workspaces:read projects:read`), so it cannot spend credits. The tile shows today's daily build credits and an estimated balance. Lovable reports usage, not the balance, so set the starting point from **Settings → Plans & credit usage** with `./bin/lovable set-balance 120`. Sigmarium then subtracts usage beyond the daily credits. Remove the access with `./bin/lovable logout`.

</details>

<details>
<summary>Customize your panel</summary>

Select **Arrange** or press and hold a tile. Choose one, two, or three columns, then drag the tiles into place. Click a tile's icon to preview the service icon in different colors. Expand **Other symbols** to pick another symbol or use an image from your Mac. **Done** saves your layout on this Mac. Select **Reset order** to restore the default order while keeping your icons.

While arranging, open the settings gear to set tile motion to follow macOS, stay on, or stay off.

Sigmarium uses icons from the installed apps when available and provides built-in symbols for other setups.

Sigmarium matches these preferences to each account when the quota source identifies it, and to its provider slot otherwise.

</details>

<details>
<summary>Local data and cost estimates</summary>

Sigmarium reads quota measurements from the local CodexBar CLI and, for registered Codex workspaces, from the official Codex CLI. It converts used percentages into remaining percentages and shows the reset times provided by each service. When data is unavailable or stale, the panel marks that state. For Antigravity, additional model families appear when CodexBar returns measured limits for them. A star appears when the collector can verify the current Antigravity desktop session. CLI quota readings work independently of that session.

The service tiles use bundled Claude, Codex, and [Antigravity product icons](https://antigravity.google/press/). The marks identify their respective services.

Provider sign-in stays with CodexBar and the provider's own tools. Sigmarium sends no prompts to models. Account emails that a provider returns can appear in local tooltips. The quota cache and terminal diagnostics omit those addresses.

API costs are local estimates based on available conversation usage logs and the bundled prices. The costs-by-project view uses local project names. Quota windows and estimated costs describe different measurements.

The indicator reports whether your displayed quotas are current. The refresh button sits beside the time of the latest measurement.

</details>

<details>
<summary>Development and support</summary>

- Run the tests with `python3 -m unittest discover -s app/tests`.
- Build a separate app with `./bin/build "/path/to/Sigmarium.app"`.
- The website is plain HTML, CSS and JavaScript in `docs/`, served by GitHub Pages. Preview it with `python3 -m http.server --directory docs` and open http://localhost:8000/.
- Read [Contributing](.github/CONTRIBUTING.md) or [open an issue](https://github.com/artemhobotun/Sigmarium/issues/new/choose) for help.
- Send security reports through [GitHub's private reporting form](https://github.com/artemhobotun/Sigmarium/security/advisories/new). See the [security policy](.github/SECURITY.md).

</details>

[Русская инструкция](docs/README.ru.md) · [Contributing](.github/CONTRIBUTING.md) · [MIT License](LICENSE)
