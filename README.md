# Cyber Arena FPS

Процедурный 3D FPS для Android на Godot 4.3 / GDScript. Геометрия арены, сетка пола, бластер, дроны, частицы и звуковые сигналы генерируются в проекте; внешние игровые ассеты не используются.

## Управление

- **Android:** виртуальный джойстик слева — движение; свайп справа — обзор; кнопка «РЫВОК» — Dash.
- **Клавиатура:** WASD / стрелки — движение; Shift или Space — Dash.
- Автоогонь включается, когда прицел захватывает дрона.

## Сборка Android

Проект проверен и экспортирован с Godot 4.3, Android SDK 34 и OpenJDK 17. В Android-пресете включены `arm64-v8a` и `armeabi-v7a`; package ID — `com.cyberarena.fps`.

```sh
godot --headless --export-debug "Android" game.apk
```

Для проверки проекта в headless-среде, где установлен только простой text driver:

```sh
godot --language en --text-driver Dummy --headless --path . --quit
```
