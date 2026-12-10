# Native source provenance and migration

Original project: https://github.com/1AliceLiu/zuozuo-diary
Imported public source: cb99175a52b52cabcb4caebf60914d8a259fcd73 (GPL-2.0-or-later).

`native-core` retains the tested data model, strict Android-compatible backup contract and atomic repository.
`native-ui` retains all native iOS screens and services as a SwiftPM library. Day mounts its public view.
App Fair preferences are installed by Rust and opened from the existing Pets/settings page.
The web target is a project information page, not an implementation of the native diary.

The new bundle identity has a separate local container. Transfer an existing diary only by explicit
backup/export and confirmed import; no existing Android app or signing key is changed.

Historical native tests are not evidence of Day-hosted behavior. The new host must pass its own
integration, UI, backup, lifecycle and screenshot checks before a release is submitted.
