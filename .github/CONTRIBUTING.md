# Contributing to Sigmarium

UI improvements, provider compatibility fixes, and documentation translations are welcome. For a larger change, open an issue so the maintainers can agree on the scope with you.

## Local checks

~~~sh
python3 -m unittest discover -s app/tests
build_dir="$(mktemp -d)"
./bin/build "$build_dir/Sigmarium.app"
codesign --verify --strict "$build_dir/Sigmarium.app"
~~~

Use macOS 14+ and Xcode Command Line Tools. The tests use synthetic data. If you attach a screenshot or a sample response, replace account identities and real usage figures with demo values.

Keep pull requests focused. Include the user-facing behavior, the commands you ran, and screenshots for visible changes. Code contributions are accepted under the [MIT License](../LICENSE).

## Updating the demo

Keep docs/demo.png as the static preview. For a recorded demo, use test accounts or fixture data. Store the file in docs/assets/ and use the existing figure in docs/index.html with a poster and playback controls.
