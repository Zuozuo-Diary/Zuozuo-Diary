# Working on this Day app

This app hosts the native SwiftUI pet diary through Day and installs the real App Fair settings
provider. The web target is a project information page. The diary UI is currently Simplified Chinese.

## Day documentation

Start with [For AI Agents](https://daybrite.dev/docs/reference/for-agents), the concise reference for
Day's conventions, reactive patterns, APIs, and development workflow.

- [Machine-readable documentation index](https://daybrite.dev/llms.txt): discover the relevant
  guides and detailed references before implementing a feature.
- [API tour](https://daybrite.dev/docs/reference/api-tour): examples of pieces, state, layout, navigation,
  localization, and accessibility.
- [Testing with dayscript](https://daybrite.dev/docs/how-to/dayscript): drive the app, assert behavior,
  and capture screenshots.

Use examples with the API supported by this project's Day dependency version. Check
`day <command> --help` for the installed CLI's options.

## Project map

- `src/lib.rs`: the native view factory and Settings/About through `day-piece-settings`.
- `src/capture.rs`: isolated simulator screenshot navigation, separate from interaction tests.
- `src/pages.rs`: localized project information for web.
- `native-core/`: local data, reports, atomic persistence and the backup contract.
- `native-ui/`: native screens, authentication, photos, ZIP, PDF and reminders.
- `native-tests/`: XCTest host configuration and tests targeting the actual Day app.
- `scripts/test-native-host.sh`: CI simulator tests and retained results.
- `resource/locales/<locale>/app.ftl`: app-owned UI strings.
- `resource/`: bundled vectors, images, fonts, and data assets.
- `dayscript/ios.yaml` and `dayscript/web.yaml`: target-specific walkthroughs and screenshots.
- `Day.toml`: app identity, targets, window options, and permissions.
- `platform/ios/Runner/main.swift`: Day entry and main-thread App Fair settings bridge.
- `platform/`: app-owned native sources and configuration; build projects are generated under `build/`.

## Conventions

- Add new user-facing strings, including errors and accessibility labels, to
  `resource/locales/<locale>/app.ftl` in every app locale. Reference them through auto-generated
  symbolic accessors such as `res::str::field_name()`, never raw unlocalized strings in UI code.
  Format messages on the UI thread when doing asynchronous work.
- Reference bundled resources through generated `res::images`, `res::vectors`, `res::fonts`,
  and `res::assets` constants. Mark monochrome UI glyphs with `.template()` so they follow the theme.
- Add accessibility information where native semantics are insufficient: localized `.a11y`
  labels for controls and meaningful images, heading roles for headings, and hints when an
  action needs explanation. Mark purely decorative images with `.decorative()`. Preserve native
  control roles and values; a scripting ID does not replace an accessible label.
- Give interactive pieces stable `.id(day::id!(snake_case_id))` names for scripting and
  accessibility.
- Use the `Space` scale (`Space::S`, `Space::L`, …) for gaps and padding, and semantic fonts
  (`Font::Headline`) for text, rather than point values.
- Keep shared state in `Scene`, accessed through `Scene::ambient()`. Use reactive bindings for
  controls and untracked reads in action callbacks when no subscription is intended.
- Prefer semantic pieces such as `form`, `section`, and `labeled` over custom layout.
- Add portable project pages to `src/pages.rs` and matching `dayscript/web.yaml` steps,
  asserting text through localization keys. Native diary changes belong in `native-ui`.
- Never seed demo data into normal storage. Capture/test modes isolate files, preferences,
  application lock and notification effects. Device release builds always use normal mode.
- Keep test fixtures in the repository. Synthetic test text is separate from shipped UI text.

## Validation

Run `cargo fmt --all`, `cargo fmt --all -- --check`, `cargo test`, and
`cargo clippy --all-targets -- -D warnings`. Run `day lint` and build the affected targets.

`Cargo.toml` adds a short list of Clippy lints to the defaults, and every warning is an error in
CI. The list covers `unwrap()` outside tests, `unsafe` without a `// SAFETY:` comment, and
leftover `dbg!`, `todo!` and `unimplemented!`. Fix a finding in the code rather than adding
`#[allow(...)]`. Where the lint is wrong for one site, use
`#[expect(clippy::<lint>, reason = "…")]` on the narrowest item with a specific reason. Do not
remove lints from the `[lints.clippy]` table unless the project's owner asks for a change;
`day lint` reports a default lint that is missing, and `day lint --fix` adds it.
Run the matching target walkthrough (see README for isolated capture flags) and inspect the
screenshots of changed screens. Use `day drive -t <target> --steps-json '[…]'` to inspect a
running app. Available Day MCP tools provide equivalent launch and drive operations.

## Dependency versions

Before Day 1.0, dependencies on Day and other Daybrite-owned 0.x crates use `"0.*"`.
Keep package release versions concrete and third-party requirements separate. Commit Cargo.lock
and use --locked when the app needs a fixed dependency set. Updating the lock may require code
changes; compatibility between Day 0.x releases is not guaranteed.
