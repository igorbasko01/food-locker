# Changelog

## [1.29.0](https://github.com/igorbasko01/food-locker/compare/v1.28.1...v1.29.0) (2026-12-15)


### Features

* add a first-run tutorial to Home ([#190](https://github.com/igorbasko01/food-locker/issues/190)) ([b68dbd0](https://github.com/igorbasko01/food-locker/commit/b68dbd038cb79a563f366f72a68133225d42b288))
* redesign Home as the daily-actions screen ([#188](https://github.com/igorbasko01/food-locker/issues/188)) ([814dc4d](https://github.com/igorbasko01/food-locker/commit/814dc4d94707902bed7172f5bb9f4bad3ca245a8))

## [1.28.1](https://github.com/igorbasko01/food-locker/compare/v1.28.0...v1.28.1) (2026-12-06)


### Bug Fixes

* upgrade Gradle so release APK builds on Flutter 3.50 ([#186](https://github.com/igorbasko01/food-locker/issues/186)) ([8acba68](https://github.com/igorbasko01/food-locker/commit/8acba682f987db26601dc319af358bea88be76a7))

## [1.28.0](https://github.com/igorbasko01/food-locker/compare/v1.27.0...v1.28.0) (2026-12-06)


### Features

* show max weight lost on the weight tab ([#184](https://github.com/igorbasko01/food-locker/issues/184)) ([76728ae](https://github.com/igorbasko01/food-locker/commit/76728ae9d0bf6a1d5202780a75e4e5bac98d50f1))

## [1.27.0](https://github.com/igorbasko01/food-locker/compare/v1.26.0...v1.27.0) (2026-11-03)


### Features

* count days with 5+ bites in the daily average ([#174](https://github.com/igorbasko01/food-locker/issues/174)) ([c37c22b](https://github.com/igorbasko01/food-locker/commit/c37c22bf3577ab4572dc53ee7a5eadf1e128b91a)), closes [#173](https://github.com/igorbasko01/food-locker/issues/173)

## [1.26.0](https://github.com/igorbasko01/food-locker/compare/v1.25.0...v1.26.0) (2026-10-28)


### Features

* connect to the bite-tracker bracelet over BLE on Android ([#169](https://github.com/igorbasko01/food-locker/issues/169)) ([70415f5](https://github.com/igorbasko01/food-locker/commit/70415f55ba5a839dbee87f1925e32801d59cd66b))

## [1.25.0](https://github.com/igorbasko01/food-locker/compare/v1.24.0...v1.25.0) (2026-10-21)


### Features

* show boundary weights above the BMI scale ([#166](https://github.com/igorbasko01/food-locker/issues/166)) ([b554007](https://github.com/igorbasko01/food-locker/commit/b554007235c9f7cfb2572bd389cbc75baeb0d803))

## [1.24.0](https://github.com/igorbasko01/food-locker/compare/v1.23.0...v1.24.0) (2026-10-17)


### Features

* show weights with two decimals ([#162](https://github.com/igorbasko01/food-locker/issues/162)) ([6f9c014](https://github.com/igorbasko01/food-locker/commit/6f9c01445a6076ae6f567532095f4e21b413968a))

## [1.23.0](https://github.com/igorbasko01/food-locker/compare/v1.22.0...v1.23.0) (2026-10-13)


### Features

* add a text backup format so web exports can open the share sheet ([#157](https://github.com/igorbasko01/food-locker/issues/157)) ([5ffd5b6](https://github.com/igorbasko01/food-locker/commit/5ffd5b60ef7fd3d743073f97a992065c6aee5cf0))
* make the web PWA work offline with a precaching service worker ([#160](https://github.com/igorbasko01/food-locker/issues/160)) ([69f18d9](https://github.com/igorbasko01/food-locker/commit/69f18d9c3b1095c6d0b0db14310575fda713b50f))
* show a TEST banner in test builds ([#152](https://github.com/igorbasko01/food-locker/issues/152)) ([#153](https://github.com/igorbasko01/food-locker/issues/153)) ([b9628b5](https://github.com/igorbasko01/food-locker/commit/b9628b502d14cc04a6c84afa287f1c8a2db521e9))

## [1.22.0](https://github.com/igorbasko01/food-locker/compare/v1.21.0...v1.22.0) (2026-10-07)


### Features

* request persistent storage on web and warn when it is denied ([#150](https://github.com/igorbasko01/food-locker/issues/150)) ([0c33a7a](https://github.com/igorbasko01/food-locker/commit/0c33a7a812016fa471ab0566d280a2bbde12d5f7))

## [1.21.0](https://github.com/igorbasko01/food-locker/compare/v1.20.0...v1.21.0) (2026-10-01)


### Features

* add a Flutter web build target and PWA shell ([#147](https://github.com/igorbasko01/food-locker/issues/147)) ([dd83326](https://github.com/igorbasko01/food-locker/commit/dd83326f7d8c5390b499d3587b4f97eb994d1995))


### Bug Fixes

* open the Bite store on web with sqlite3 WASM and the drift worker ([#149](https://github.com/igorbasko01/food-locker/issues/149)) ([9edaf15](https://github.com/igorbasko01/food-locker/commit/9edaf1518df9032549d8f2a68ca11817c653aede))

## [1.20.0](https://github.com/igorbasko01/food-locker/compare/v1.19.0...v1.20.0) (2026-09-24)


### Features

* show current BMI on a banded scale (underweight / healthy / overweight / obese) ([#138](https://github.com/igorbasko01/food-locker/issues/138)) ([ee47c22](https://github.com/igorbasko01/food-locker/commit/ee47c2283ec9516b78b07b3420aeb2b9e683cf86))
* **weight:** delete a weight only from the edit dialog ([#136](https://github.com/igorbasko01/food-locker/issues/136)) ([#137](https://github.com/igorbasko01/food-locker/issues/137)) ([53929df](https://github.com/igorbasko01/food-locker/commit/53929df8415e7e7c98465526039e1e05962d34ef))
* work in kilograms everywhere, display in a preferred unit from Settings ([#135](https://github.com/igorbasko01/food-locker/issues/135)) ([fd1eb30](https://github.com/igorbasko01/food-locker/commit/fd1eb30d9d6e44c41a83f6a4d84a7b60c288be16))


### Bug Fixes

* make backup export and import work on web ([#139](https://github.com/igorbasko01/food-locker/issues/139)) ([15d2632](https://github.com/igorbasko01/food-locker/commit/15d26321de8c8ab38dbdf7179cf1320d6561efcc))
* measure heatmap weeks mean-to-mean and scale cell colour to the grid ([#145](https://github.com/igorbasko01/food-locker/issues/145)) ([669c838](https://github.com/igorbasko01/food-locker/commit/669c8385ae110eaeae74e9ffbf4320cb7e68408c))
* name the weeks the weekly-change tile compares and drop the span gate ([#146](https://github.com/igorbasko01/food-locker/issues/146)) ([401a495](https://github.com/igorbasko01/food-locker/commit/401a49539205e407a30cc7d2a98fdd94fa6919dd))

## [1.19.0](https://github.com/igorbasko01/food-locker/compare/v1.18.0...v1.19.0) (2026-09-10)


### Features

* add a 52-week weight-change heatmap to Home ([#114](https://github.com/igorbasko01/food-locker/issues/114)) ([55ba43f](https://github.com/igorbasko01/food-locker/commit/55ba43f35d68a49e738ae972457cf2a639d0dc0d))
* capture the user's height in Settings, in metric or imperial ([#133](https://github.com/igorbasko01/food-locker/issues/133)) ([6b9fefc](https://github.com/igorbasko01/food-locker/commit/6b9fefc7acb47aab223356ea7da2bd4d18ff4b6d))
* explain the Home heatmap cells and gate weeks on span ([#131](https://github.com/igorbasko01/food-locker/issues/131)) ([5fcd67b](https://github.com/igorbasko01/food-locker/commit/5fcd67b467c37b2bddfe6ab95250de9f101774e2))
* remove the Home streak banners and overeating analytics ([#112](https://github.com/igorbasko01/food-locker/issues/112)) ([5549abd](https://github.com/igorbasko01/food-locker/commit/5549abd3c05d830fb2de0d774ce2a594338c4e70))
* show the weekday alongside every displayed date ([#116](https://github.com/igorbasko01/food-locker/issues/116)) ([#128](https://github.com/igorbasko01/food-locker/issues/128)) ([4a745f1](https://github.com/igorbasko01/food-locker/commit/4a745f1184804163484bda13f1154c2d42148234))
* weight tab stat tiles show change, not three flavours of lowest weight ([#134](https://github.com/igorbasko01/food-locker/issues/134)) ([31150af](https://github.com/igorbasko01/food-locker/commit/31150af09ed6319a32e2f7fe0734f3b77921311b))

## [1.18.0](https://github.com/igorbasko01/food-locker/compare/v1.17.0...v1.18.0) (2026-08-28)


### Features

* clear all stored data from Settings ([#101](https://github.com/igorbasko01/food-locker/issues/101)) ([#111](https://github.com/igorbasko01/food-locker/issues/111)) ([4fedd5e](https://github.com/igorbasko01/food-locker/commit/4fedd5ea3aa803b5961b8657269e398b66587f71))
* pick the weight history range from five presets ([#97](https://github.com/igorbasko01/food-locker/issues/97)) ([b6373d6](https://github.com/igorbasko01/food-locker/commit/b6373d62e9451bf5c607792bd05a4a59833dd665))


### Bug Fixes

* confirm before an import replaces stored data ([#106](https://github.com/igorbasko01/food-locker/issues/106)) ([a300ef4](https://github.com/igorbasko01/food-locker/commit/a300ef4f6377cc01cac74fc4ebcce26b0ead5837))
* name the selected history range on Home ([#99](https://github.com/igorbasko01/food-locker/issues/99)) ([#110](https://github.com/igorbasko01/food-locker/issues/110)) ([044e429](https://github.com/igorbasko01/food-locker/commit/044e429664bc9b350471770d95f16e1bfe5a08a1))
* refresh the managers after a backup restore ([#98](https://github.com/igorbasko01/food-locker/issues/98)) ([#109](https://github.com/igorbasko01/food-locker/issues/109)) ([265b4d9](https://github.com/igorbasko01/food-locker/commit/265b4d9587d9b6a877502dfef9b85efed60def98))

## [1.17.0](https://github.com/igorbasko01/food-locker/compare/v1.16.1...v1.17.0) (2026-08-17)


### Features

* add side-by-side test APK build workflow ([#95](https://github.com/igorbasko01/food-locker/issues/95)) ([333ac71](https://github.com/igorbasko01/food-locker/commit/333ac7173ae5363122877a057889a0b5c8584643))
* show a progress toast while importing or exporting a backup ([#96](https://github.com/igorbasko01/food-locker/issues/96)) ([f395723](https://github.com/igorbasko01/food-locker/commit/f395723d58aec310ab192713c30f4f887761ba5d))
* show the day's total bites in the meal breakdown ([#94](https://github.com/igorbasko01/food-locker/issues/94)) ([a4ddcb7](https://github.com/igorbasko01/food-locker/commit/a4ddcb7eff1593f377523975b1c6472a24bcbac7))
* show the selected day's body weight on bite analytics ([#93](https://github.com/igorbasko01/food-locker/issues/93)) ([7095b0a](https://github.com/igorbasko01/food-locker/commit/7095b0a23faa30705215c76b86011eb94244c063))


### Bug Fixes

* refresh bite tab count and current meal on tab switch and resume ([#91](https://github.com/igorbasko01/food-locker/issues/91)) ([1458a52](https://github.com/igorbasko01/food-locker/commit/1458a52d69f482ffbab2c565d08995c8ecf1a7cb))

## [1.16.1](https://github.com/igorbasko01/food-locker/compare/v1.16.0...v1.16.1) (2026-07-17)


### Bug Fixes

* overlay weight as a trend line and de-crowd chart date labels ([#89](https://github.com/igorbasko01/food-locker/issues/89)) ([da1a4ec](https://github.com/igorbasko01/food-locker/commit/da1a4ec56b1e58a65177fb63f6bd655b30e5a295))

## [1.16.0](https://github.com/igorbasko01/food-locker/compare/v1.15.0...v1.16.0) (2026-07-17)


### Features

* accessibility polish for bite analytics (Phase 6) ([#87](https://github.com/igorbasko01/food-locker/issues/87)) ([85f7ffd](https://github.com/igorbasko01/food-locker/commit/85f7ffdc791484a466ed0d069a3879c1e36914c8))
* body weight as a second bar on the bite chart (Phase 5) ([#85](https://github.com/igorbasko01/food-locker/issues/85)) ([8cb861e](https://github.com/igorbasko01/food-locker/commit/8cb861e74e19e44c65eb77c623b60377ab78f378))
* show app version on the Home tab ([#88](https://github.com/igorbasko01/food-locker/issues/88)) ([8a6d6cf](https://github.com/igorbasko01/food-locker/commit/8a6d6cf5a385168dedce3e95ed249622761c3e06))

## [1.15.0](https://github.com/igorbasko01/food-locker/compare/v1.14.0...v1.15.0) (2026-07-17)


### Features

* 30-day average meal size stat tile (Phase 2) ([#82](https://github.com/igorbasko01/food-locker/issues/82)) ([935a86d](https://github.com/igorbasko01/food-locker/commit/935a86d0b13c6a457b07e3b7e67773cb6337dc40))
* current-meal bites on the Bite page (Phase 4) ([#84](https://github.com/igorbasko01/food-locker/issues/84)) ([4a553f9](https://github.com/igorbasko01/food-locker/commit/4a553f939778f41d8d1d1b3ef94b827539754007))
* locale-aware dates in charts and stats (Phase 1) ([#80](https://github.com/igorbasko01/food-locker/issues/80)) ([6dba39a](https://github.com/igorbasko01/food-locker/commit/6dba39a1c702b8354df9e89f0ee0083b8f6708a0))
* pickable breakdown day (Phase 3) ([#83](https://github.com/igorbasko01/food-locker/issues/83)) ([9ab5270](https://github.com/igorbasko01/food-locker/commit/9ab5270406bbe6ace295b0f1be07b306cc0de9c7))

## [1.14.0](https://github.com/igorbasko01/food-locker/compare/v1.13.0...v1.14.0) (2026-07-16)


### Features

* analytics accessibility polish (Phase 9) ([#77](https://github.com/igorbasko01/food-locker/issues/77)) ([b4c0840](https://github.com/igorbasko01/food-locker/commit/b4c08405a00a59d639dc446cd04b974821820ffd))
* averages + max stat tiles (Phase 6) ([#73](https://github.com/igorbasko01/food-locker/issues/73)) ([f4aa698](https://github.com/igorbasko01/food-locker/commit/f4aa698b718c6907d5e502e2ebf841210d5e433c))
* daily meal breakdown card (Phase 8) ([#76](https://github.com/igorbasko01/food-locker/issues/76)) ([2dc7550](https://github.com/igorbasko01/food-locker/commit/2dc75502022ed3effff9f3812914aa178b8aefa2))
* meals-per-day summary (Phase 7) ([#75](https://github.com/igorbasko01/food-locker/issues/75)) ([244eb40](https://github.com/igorbasko01/food-locker/commit/244eb40fb42c9ff635bec62e8ddecc12f92815eb))
* reuse StatTile on the Weight tab (Phase 10) ([#78](https://github.com/igorbasko01/food-locker/issues/78)) ([9cb96dc](https://github.com/igorbasko01/food-locker/commit/9cb96dc32ea57693c04d29214fa2dbf5278ccc36))

## [1.13.0](https://github.com/igorbasko01/food-locker/compare/v1.12.0...v1.13.0) (2026-07-15)


### Features

* add dailyBiteCounts repository query for bite analytics ([#66](https://github.com/igorbasko01/food-locker/issues/66)) ([fc3d274](https://github.com/igorbasko01/food-locker/commit/fc3d274db790de432ed7bcd04bf9ba8a5f7d3f3e))
* bite analytics screen scaffold + navigation (Phase 4) ([#71](https://github.com/igorbasko01/food-locker/issues/71)) ([5be2fe0](https://github.com/igorbasko01/food-locker/commit/5be2fe08058240c3abe4a6e939d3d1e8eeb8eaf3))
* bite meal clustering — BiteAnalytics Phase 3 ([#70](https://github.com/igorbasko01/food-locker/issues/70)) ([91bce31](https://github.com/igorbasko01/food-locker/commit/91bce317a5bb2b70039070f4f35f064584957919))
* daily bites chart card (Phase 5) ([#72](https://github.com/igorbasko01/food-locker/issues/72)) ([942673e](https://github.com/igorbasko01/food-locker/commit/942673e2cae124311f5167cb3e9b2ca12bda457a))

## [1.12.0](https://github.com/igorbasko01/food-locker/compare/v1.11.0...v1.12.0) (2026-07-14)


### Features

* export/import pacing_config in backup archive ([#63](https://github.com/igorbasko01/food-locker/issues/63)) ([24993c6](https://github.com/igorbasko01/food-locker/commit/24993c604d6eb86af0a3f7bea2a63229a5182066))

## [1.11.0](https://github.com/igorbasko01/food-locker/compare/v1.10.0...v1.11.0) (2026-07-13)


### Features

* bite pacing countdown timer and pacing-coloured tap button ([#62](https://github.com/igorbasko01/food-locker/issues/62)) ([38059fb](https://github.com/igorbasko01/food-locker/commit/38059fb896027d74fea6da66f52b2275fbb9eb02))


### Bug Fixes

* center bite screen content on full screen width ([#60](https://github.com/igorbasko01/food-locker/issues/60)) ([82ff30e](https://github.com/igorbasko01/food-locker/commit/82ff30e1784f120b975648edb53f2d3a2be50a57))

## [1.10.0](https://github.com/igorbasko01/food-locker/compare/v1.9.0...v1.10.0) (2026-07-13)


### Features

* keep screen awake for 15s after each bite ([#59](https://github.com/igorbasko01/food-locker/issues/59)) ([e847371](https://github.com/igorbasko01/food-locker/commit/e84737133b1cd78677def45a3196bde404cb4dcf))
* reorder bite tab, center bite screen, and plan follow-ups ([#57](https://github.com/igorbasko01/food-locker/issues/57)) ([680948e](https://github.com/igorbasko01/food-locker/commit/680948ed0479e25633e9b4a00b7bb570c4400765))

## [1.9.0](https://github.com/igorbasko01/food-locker/compare/v1.8.0...v1.9.0) (2026-07-13)


### Features

* add bite logging screen with today's count (bite-pacing Phase 4) ([#54](https://github.com/igorbasko01/food-locker/issues/54)) ([3e1a0c2](https://github.com/igorbasko01/food-locker/commit/3e1a0c22774328b241ff01080579c80c2665ad18))
* add BiteRepository seam over Drift (bite-pacing Phase 3) ([#53](https://github.com/igorbasko01/food-locker/issues/53)) ([361c3b9](https://github.com/igorbasko01/food-locker/commit/361c3b9bf1588db2fc17e5de30dc69e4f493b8f8))
* add Drift bite log store (bite-pacing Phase 1) ([#51](https://github.com/igorbasko01/food-locker/issues/51)) ([24d2af6](https://github.com/igorbasko01/food-locker/commit/24d2af6a09590bd285e05848645d05603573aad6))
* add flutter-emulator-run skill ([#47](https://github.com/igorbasko01/food-locker/issues/47)) ([#48](https://github.com/igorbasko01/food-locker/issues/48)) ([e54f4e4](https://github.com/igorbasko01/food-locker/commit/e54f4e4002623dfd77c48dab323616cbbce114e2))
* add pacing visualization to bite screen (bite-pacing Phase 5) ([#55](https://github.com/igorbasko01/food-locker/issues/55)) ([395fabf](https://github.com/igorbasko01/food-locker/commit/395fabffa0bdec0d796c3febef8a2cf118165d0a))
* add pacing_config table with default seed (bite-pacing Phase 2) ([#52](https://github.com/igorbasko01/food-locker/issues/52)) ([bbb82a1](https://github.com/igorbasko01/food-locker/commit/bbb82a1b7865b2e8e0c69ba669540ca1375b55b2))
* add resolve-github-issue skill ([#44](https://github.com/igorbasko01/food-locker/issues/44)) ([#45](https://github.com/igorbasko01/food-locker/issues/45)) ([63ffd48](https://github.com/igorbasko01/food-locker/commit/63ffd486ddc5425697e0781e15b25f16d18c9710))
* two-store CSV backup for the bite log (bite-pacing Phases 6 & 7) ([#56](https://github.com/igorbasko01/food-locker/issues/56)) ([4c6f573](https://github.com/igorbasko01/food-locker/commit/4c6f5738fc72c5d3e0f18046f814171fb9e7761e))

## [1.8.0](https://github.com/igorbasko01/food-locker/compare/v1.7.1...v1.8.0) (2026-06-17)


### Features

* remove food tracking and transition to weight-only tracking ([#38](https://github.com/igorbasko01/food-locker/issues/38)) ([5356406](https://github.com/igorbasko01/food-locker/commit/5356406ea93aa6dc63d5ba5e668d49a244931fdf))

## [1.7.1](https://github.com/igorbasko01/food-locker/compare/v1.7.0...v1.7.1) (2026-05-20)


### Bug Fixes

* break overeating streak when food tracking day is missing ([#36](https://github.com/igorbasko01/food-locker/issues/36)) ([1831743](https://github.com/igorbasko01/food-locker/commit/183174309b43c00457c58f3249fc1119b16a8270))

## [1.7.0](https://github.com/igorbasko01/food-locker/compare/v1.6.0...v1.7.0) (2026-05-19)


### Features

* remove manual overate toggle and derive it dynamically from weight ([#34](https://github.com/igorbasko01/food-locker/issues/34)) ([7340ebb](https://github.com/igorbasko01/food-locker/commit/7340ebb226c5815ab8c863384784e18f6060fe8c))

## [1.6.0](https://github.com/igorbasko01/food-locker/compare/v1.5.1...v1.6.0) (2026-04-02)


### Features

* **weight:** add lowest weight statistics for all-time, 30d, 7d with… ([#31](https://github.com/igorbasko01/food-locker/issues/31)) ([838eae2](https://github.com/igorbasko01/food-locker/commit/838eae255f83c6f6148350ab95730dbdc028a21a))
* **weight:** add support for editing and deleting weight entries ([#29](https://github.com/igorbasko01/food-locker/issues/29)) ([fb46285](https://github.com/igorbasko01/food-locker/commit/fb46285e77886d63ad3eb11c09998dfb3420ea5e))

## [1.5.1](https://github.com/igorbasko01/food-locker/compare/v1.5.0...v1.5.1) (2026-03-31)


### Bug Fixes

* handle null overate in FoodDay for backward compatibility ([#27](https://github.com/igorbasko01/food-locker/issues/27)) ([ca75423](https://github.com/igorbasko01/food-locker/commit/ca754235ba7185746b31a84db89d4f2f5fd69a95))

## [1.5.0](https://github.com/igorbasko01/food-locker/compare/v1.4.0...v1.5.0) (2026-03-31)


### Features

* add body weight tracking feature with fl_chart visualization ([9836314](https://github.com/igorbasko01/food-locker/commit/98363145e72b70803ab76232a10652abe5c0c546))
* allow adjusting meal/snack time via long press ([#24](https://github.com/igorbasko01/food-locker/issues/24)) ([165d486](https://github.com/igorbasko01/food-locker/commit/165d486e6b2cf6581a5c433c68ce77aa210767af))

## [1.4.0](https://github.com/igorbasko01/food-locker/compare/v1.3.0...v1.4.0) (2026-03-28)


### Features

* add overeating streak banner to home page ([#22](https://github.com/igorbasko01/food-locker/issues/22)) ([1c9c8fc](https://github.com/igorbasko01/food-locker/commit/1c9c8fc010bcc89fb0c6ff78d920ddb2de7bfe7d))
* **ui:** add weekday indicator to history and home pages ([#20](https://github.com/igorbasko01/food-locker/issues/20)) ([e929acf](https://github.com/igorbasko01/food-locker/commit/e929acf1a63597e85dbdf2ff0ac0902000ae2492))

## [1.3.0](https://github.com/igorbasko01/food-locker/compare/v1.2.0...v1.3.0) (2026-03-28)


### Features

* allow editing historical days with time picker ([#19](https://github.com/igorbasko01/food-locker/issues/19)) ([6ecbc27](https://github.com/igorbasko01/food-locker/commit/6ecbc27c5688211d7f96a6ae9d13e8cfa3fc211d))
* **days:** add overate tracking per day ([#16](https://github.com/igorbasko01/food-locker/issues/16)) ([e8901ac](https://github.com/igorbasko01/food-locker/commit/e8901acbedf9c51efdec5965c435170c2ec856fb))
* show food day date and add refresh button on home page ([#18](https://github.com/igorbasko01/food-locker/issues/18)) ([976dcd8](https://github.com/igorbasko01/food-locker/commit/976dcd816387c120d4a1a700d3ae43ce4dc2ca9d))

## [1.2.0](https://github.com/igorbasko01/food-locker/compare/v1.1.1...v1.2.0) (2026-03-14)


### Features

* **ci:** attach compiled apk to github release assets ([#11](https://github.com/igorbasko01/food-locker/issues/11)) ([f8e2f30](https://github.com/igorbasko01/food-locker/commit/f8e2f30469ed18820b3243f938715f5e2bfbdba6))
* Implement history page with collapsible days ([14094c2](https://github.com/igorbasko01/food-locker/commit/14094c2479d6260245dddc3f1374eca6b4f698e0))


### Bug Fixes

* **ci:** grant write permissions to build workflow to allow uploading assets to release ([#13](https://github.com/igorbasko01/food-locker/issues/13)) ([d1410af](https://github.com/igorbasko01/food-locker/commit/d1410af1fe3b86d2d4fa8ea2466cc89a053c207f))
* **ci:** trigger release workflow natively by authenticating release … ([#9](https://github.com/igorbasko01/food-locker/issues/9)) ([7d2985c](https://github.com/igorbasko01/food-locker/commit/7d2985cd5a00cf3b444ceb6c670c779a2beff0df))

## [1.1.1](https://github.com/igorbasko01/food-locker/compare/v1.1.0...v1.1.1) (2026-03-14)


### Bug Fixes

* **ci:** grant write permissions to build workflow to allow uploading assets to release ([#13](https://github.com/igorbasko01/food-locker/issues/13)) ([d1410af](https://github.com/igorbasko01/food-locker/commit/d1410af1fe3b86d2d4fa8ea2466cc89a053c207f))

## [1.1.0](https://github.com/igorbasko01/food-locker/compare/v1.0.1...v1.1.0) (2026-03-14)


### Features

* **ci:** attach compiled apk to github release assets ([#11](https://github.com/igorbasko01/food-locker/issues/11)) ([f8e2f30](https://github.com/igorbasko01/food-locker/commit/f8e2f30469ed18820b3243f938715f5e2bfbdba6))

## [1.0.1](https://github.com/igorbasko01/food-locker/compare/v1.0.0...v1.0.1) (2026-03-14)


### Bug Fixes

* **ci:** trigger release workflow natively by authenticating release … ([#9](https://github.com/igorbasko01/food-locker/issues/9)) ([7d2985c](https://github.com/igorbasko01/food-locker/commit/7d2985cd5a00cf3b444ceb6c670c779a2beff0df))

## 1.0.0 (2026-03-14)


### Features

* Implement history page with collapsible days ([14094c2](https://github.com/igorbasko01/food-locker/commit/14094c2479d6260245dddc3f1374eca6b4f698e0))
