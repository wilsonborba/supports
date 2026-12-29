# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.3.0] - 2026-12-27

### Features

- *(ui)* Upgrade `asodya_ui` to `v0.6.0` enforcing the `AS3.CHROME.MATRIX.01` responsive shell matrix across mobile (`< 600px`), tablet (`600..1023px`), and desktop (`>= 1024px`) viewports

### Bug Fixes

- *(sso)* Capture `Uri.base` synchronously before `usePathUrlStrategy()` in `lib/main.dart` and replace `MaterialApp.home` with `onGenerateRoute` and `onUnknownRoute` in `lib/app.dart` so `/sync?auth_exchange_token=...` tokens are preserved on frame 1

## [1.2.0] - 2026-12-27

### Features

- *(ui)* Adopt `asodya_ui` `v0.5.0` with calm `AsodyaPortalAuthGate` (`AS3.AUTH.GATE.01`), non-auto-redirecting auth flow, transparent RGBA WebP support robot scenes (`AS3.ASSETS.ALPHA.01`), and separate `AsodyaLanguageSelector` (`EN` / `PT` / `TH`) and `AsodyaThemeToggle` controls (`AS3.I18N.THEME.ALL11.01`)
- *(i18n)* Add persisted English, Portuguese, and Thai UI localization across auth gate, sidebar, overview, inbox filters, ticket thread, and ticket creation views

### Refactor

- *(ui)* Apply `AS3.LAWS.v1` hairline rows (`AsodyaHairlineRow`), open-canvas `AsodyaCanvasSection` ticket creation form, and stripe restraint removing decorative stripes from KPI tiles, ticket headers, message bubbles, and unselected rows

## [1.1.0] - 2026-12-27

### Features

- *(dashboard)* Adopt AS3.DASHBOARD.v2 workspace pattern via asodya_ui v0.2.0

### Bug Fixes

- *(layout)* Wrap 320px auth bootstrap status card header cleanly

### Miscellaneous Tasks

- *(gitflow)* Back-merge v1.0.0 into development and feature/main

## [1.0.0] - 2026-12-26

### Features

- *(core)* Implement Supports DDD core, DAL, domain services, and auth bootstrap
- *(ui)* Build Auth-First Supports web portal using asodya_ui v0.1.0

### Refactor

- *(core)* Enforce strict DDD boundaries and harden avatar and dev config

### Miscellaneous Tasks

- Initialize supports Flutter scaffold with DDD layout
- *(gitflow)* Promote feature/main to development for v1.0.0
