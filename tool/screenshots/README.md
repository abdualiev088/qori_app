# Скриншоты для App Store

`app_store_test.dart` рисует приложение само, без симулятора: 1206×2622 (iPhone с Dynamic Island, средний экран — обязательный размер App Store Connect), en и ru. Аккаунт, план (12-й день «33 повторений») и выученные суры подставлены в тесте; строка статуса 9:41 дорисована.

Кадры: 1 главная, 2 плеер (Al-Qalam, играет аят 2), 3 список сур, 4 карта прогресса, 5 My Method.

## Шрифты

В тесте нет сети, поэтому файлы шрифтов кладутся в папку заранее, под теми именами, под которыми их сохраняет google_fonts: `Inter_regular_<hash>.ttf`, `Inter_500_<hash>.ttf`, `Inter_600_<hash>.ttf`, `Inter_700_<hash>.ttf`, `AmiriQuran_regular_<hash>.ttf`. Хэши и адреса (`https://fonts.gstatic.com/s/a/<hash>.ttf`) — в пакете google_fonts, `lib/src/google_fonts_parts/part_i.dart` (inter) и `part_a.dart` (amiriQuran). Иконки Material берутся из Flutter SDK.

## Запуск

```
flutter test tool/screenshots/app_store_test.dart --dart-define=SHOT_FONTS=<папка со шрифтами> --dart-define=SHOT_OUT=<куда класть>
```

PNG выходят с альфа-каналом, а App Store его не принимает: перед загрузкой сохранить в RGB (например, Pillow: `Image.open(f).convert('RGB').save(f)`).
