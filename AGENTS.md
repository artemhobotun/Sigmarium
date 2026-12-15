# Sigmarium installation guide for agents

If the user asks to install Sigmarium, carry out these steps on their Mac and verify the quotas. This project requires macOS 14 or newer, Xcode Command Line Tools, and the CodexBar CLI. Follow [the English README](README.md) or [the Russian guide](docs/README.ru.md) for provider-specific details. Use the user's language in all messages.

1. Clone https://github.com/artemhobotun/Sigmarium.git if needed. Run subsequent commands from the clone.
2. Check the macOS version and run `xcode-select -p`. If the tools are missing, run `xcode-select --install` and wait for the user to complete the system prompt. If both Homebrew and CodexBar are missing, use the official installation instructions at https://brew.sh or the official CodexBar release at https://github.com/steipete/CodexBar/releases.
3. Run `./bin/install`. This installs CodexBar via Homebrew when needed, builds Sigmarium locally, and opens the app in `~/Applications`. If an unrelated app already uses that name, ask the user which instance to keep.
4. Run `open -a CodexBar`. Enable the requested services in **Settings → Providers**. From Terminal you can also run `codexbar config enable --provider codex` with `codex`, `claude`, or `antigravity` as appropriate. Reuse working sign-ins. Open the appropriate official sign-in flow when required. Let the user enter their password, approve access, or choose an account. Keep passwords, tokens, and browser cookies out of chat and logs.
5. Run `./bin/check` with the requested provider names. A `WAIT` result means CodexBar still cannot supply a measurement and names the reason, such as a broken `claude` link, a missing or old `agy`, or a lost CodexBar grant. Follow the fix it prints, then check that the user signed in to the intended account and the quota appears in CodexBar. Repeat the check when the user completes sign-in. These checks do not send prompts to models.
6. Open Sigmarium again or select the **Σ** icon and press **Refresh**. Report the services with verified quotas and any service that still needs sign-in.

For an update, open the public Sigmarium gear menu and choose **Check for Updates…**. To migrate an older installation to `Sigmarium.app`, quit the public app and run `./bin/install --update` from this repository. Both paths keep a backup and the same local preferences.

If the user wants separate Codex Personal or Business workspace cards, use the dedicated CLI profiles in [the workspace setup guide](README.md#separate-codex-personal-and-business-quotas). Ask the user to choose the intended workspace in the official sign-in flow, register each profile they want to see, and run `./bin/check codex`.

For separate Antigravity quotas, verify CodexBar 0.87.0 or later and Antigravity CLI 1.5.22 or later. Reuse registered profiles. To add a profile, run `./bin/agy-login` and let the user choose the Google account. Then run `./bin/check antigravity`.

For development, run `python3 -m unittest discover -s app/tests` and build to a new location with `./bin/build NEW_PATH.app`. Keep credentials, real account details, and private diagnostic files outside the repository.
