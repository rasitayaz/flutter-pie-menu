# Flutter Pie Menu 🥧

[![pub](https://badges.genua.fr/pub/v/pie_menu)](https://pub.dev/packages/pie_menu)
[![pub likes](https://badges.genua.fr/pub/likes/pie_menu)](https://pub.dev/packages/pie_menu)
[![web](https://img.shields.io/badge/live-web&nbsp;demo-white.svg)](https://rasitayaz.github.io/flutter-pie-menu)
[![apk](https://img.shields.io/badge/apk-android&nbsp;demo-teal.svg)](https://github.com/rasitayaz/flutter-pie-menu/raw/showcase/demo/android.zip)
[![app](https://img.shields.io/badge/app-macos&nbsp;demo-blueviolet)](https://github.com/rasitayaz/flutter-pie-menu/raw/showcase/demo/macos.zip)
[![github](https://img.shields.io/badge/github-rasitayaz-red)](https://github.com/rasitayaz)
[![buy me a coffee](https://img.shields.io/badge/buy&nbsp;me&nbsp;a&nbsp;coffee-donate-gold)](https://buymeacoffee.com/rasitayaz)

A customizable radial context menu for Flutter, inspired by Pinterest's menu.

[Try the live demo](https://rasitayaz.github.io/flutter-pie-menu)

| ![Flutter Pie Menu screenshot](https://raw.githubusercontent.com/rasitayaz/flutter-pie-menu/showcase/preview/screenshot-1.jpg) | ![Animated pie menu example](https://raw.githubusercontent.com/rasitayaz/flutter-pie-menu/showcase/preview/example-1.gif) | ![Additional pie menu demo](https://raw.githubusercontent.com/rasitayaz/flutter-pie-menu/showcase/preview/example-2.gif) |
| :-------------------------------------------------------------------------------------------------: | :----------------------------------------------------------------------------------------------: | :----------------------------------------------------------------------------------------------: |

## Table of Contents

- [Usage](#usage)
  - [Material content](#material-content)
- [Customization](#customization)
  - [Button themes](#button-themes)
  - [Custom button widgets](#custom-button-widgets)
  - [Display angle of menu buttons](#display-angle-of-menu-buttons)
  - [Specific menu position](#specific-menu-position)
  - [Opening gestures](#opening-gestures)
  - [Bounce and fade animations](#bounce-and-fade-animations)
- [Controllers and callbacks](#controllers-and-callbacks)
- [Contributing](#contributing)
- [Donation](#donation)

## Usage

Add the package with `flutter pub add pie_menu`.

Wrap the widget that responds to gestures in a `PieMenu`. Give it a list of `PieAction`s to display as circular buttons, and place it inside a `PieCanvas`.

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:pie_menu/pie_menu.dart';

Widget buildMenu({required VoidCallback onTap, required VoidCallback onLike}) {
  return PieCanvas(
    child: Center(
      child: PieMenu(
        onPressed: onTap,
        actions: [
          PieAction(
            tooltip: const Text('Like'),
            semanticsLabel: 'Like',
            onSelect: onLike,
            child: const Text('♥'),
          ),
        ],
        child: const Text('Press and hold'),
      ),
    ),
  );
}
```

`PieCanvas` defines where the menu and overlay are drawn. To draw them over the whole page, wrap your `Scaffold` in a `PieCanvas`.

```dart
PieCanvas(
  child: Scaffold(body: YourScaffoldBody()),
)
```

Use `onPressed` to handle regular taps on the menu child. Set `semanticsLabel` on actions to make them available when Flutter's accessible navigation is enabled.

### Material content

If a menu child, action, or tooltip uses a widget that requires a `Material` ancestor, such as `InkWell`, supply a transparent `Material` around the canvas or the relevant content. When `PieCanvas` wraps a `Scaffold`, place the `Material` outside the canvas so it also covers the menu overlay.

```dart
Material(
  type: MaterialType.transparency,
  child: PieCanvas(
    child: Scaffold(body: YourScaffoldBody()),
  ),
)
```

## Customization

Set `PieCanvas.theme` to give its menus a shared `PieTheme`. Set `PieMenu.theme` to override it for an individual menu.

```dart
PieCanvas(
  theme: const PieTheme(radius: 100),
  child: Column(
    children: [
      const PieMenu(child: Text('Canvas theme')),
      const PieMenu(
        theme: PieTheme(radius: 70),
        child: Text('Menu theme'),
      ),
    ],
  ),
)
```

To change just a few settings, call `PieTheme.of(context).copyWith(...)` using a context below the canvas, such as the one provided by `Builder`.

```dart
Builder(
  builder: (context) => PieMenu(
    theme: PieTheme.of(context).copyWith(radius: 70),
    child: const Text('Smaller menu'),
  ),
)
```

### Button themes

Use `buttonTheme` and `buttonThemeHovered` to set the button background and icon colors for each state.

```dart
const PieTheme(
  buttonTheme: PieButtonTheme(
    backgroundColor: Color(0xFF2196F3),
    iconColor: Color(0xFFFFFFFF),
  ),
  buttonThemeHovered: PieButtonTheme(
    backgroundColor: Color(0xFF4CAF50),
    iconColor: Color(0xFFFFFFFF),
  ),
)
```

Set `decoration` on a `PieButtonTheme` to control the button's shape, border, or background. The decoration supplies the background when present.

```dart
const PieButtonTheme(
  backgroundColor: null,
  iconColor: Color(0xFFFFFFFF),
  decoration: BoxDecoration(
    color: Color(0xFF2196F3),
    shape: BoxShape.circle,
  ),
)
```

### Custom button widgets

Use `PieAction.builder` to build an action button's content based on whether it is hovered.

```dart
PieAction.builder(
  tooltip: const Text('Like'),
  onSelect: onLike,
  builder: (hovered) {
    return Text(
      '<3',
      style: TextStyle(
        color: hovered ? const Color(0xFF4CAF50) : const Color(0xFFF44336),
      ),
    );
  },
)
```

### Display angle of menu buttons

Set `customAngle` and `customAngleAnchor` to place the menu buttons at a fixed angle.

```dart
PieTheme(
  customAngle: 90, // In degrees
  customAngleAnchor: PieAnchor.center, // start, center, end
)
```

You can also use `customAngleDiff` or `spacing` to adjust the angle between buttons, and `angleOffset` to rotate the menu.

### Specific menu position

Set `menuAlignment` to anchor the menu to its child regardless of where the user presses. Use `menuDisplacement` to offset that position.

```dart
PieTheme(
  menuAlignment: Alignment.center,
  menuDisplacement: Offset(0, -12),
)
```

<a id="regular-press-long-press-or-right-click-to-open-the-menu"></a>

### Opening gestures

Use `regularPressShowsMenu` to open the menu on a tap. Use `longPressShowsMenu` and `longPressDuration` to configure long presses.

```dart
PieTheme(
  regularPressShowsMenu: true,
  longPressShowsMenu: true,
  longPressDuration: const Duration(milliseconds: 500),
)
```

Use `rightClickShowsMenu` and `leftClickShowsMenu` to control which mouse buttons can open the menu.

```dart
PieTheme(
  rightClickShowsMenu: true,
  leftClickShowsMenu: false,
)
```

### Bounce and fade animations

Set `pieBounceDuration` to `Duration.zero` to skip the action buttons' bounce and entrance scaling. `fadeDuration` controls the menu and overlay fade independently. Set both durations to `Duration.zero` for an instant opening. To skip the child widget's bounce on press, set `childBounceEnabled` to `false`.

```dart
const PieTheme(
  pieBounceDuration: Duration.zero,
  fadeDuration: Duration(milliseconds: 250),
)
```

## Controllers and callbacks

Pass a `PieMenuController` to a `PieMenu` to call `openMenu`, `closeMenu`, or `toggleMenu`. Create it in your widget's `State` and dispose of it with that state.

```dart
final _menuController = PieMenuController();

void _openMenu() {
  _menuController.openMenu(menuAlignment: Alignment.center);
}

@override
void dispose() {
  _menuController.dispose();
  super.dispose();
}
```

Pass `_menuController` as the menu's `controller`. To close whichever menu is open on a canvas, give `PieCanvas` a `PieCanvasController` and call `closeMenu()` on it.

Use `PieMenu.onToggle` for one menu or `PieCanvas.onMenuToggle` for any menu on the canvas. Both callbacks receive a boolean that indicates whether the menu is open.

```dart
PieCanvas(
  onMenuToggle: (isOpen) => debugPrint('Canvas menu open: $isOpen'),
  child: PieMenu(
    onToggle: (isOpen) => debugPrint('Menu open: $isOpen'),
    child: const Text('Press and hold'),
  ),
)
```

## Contributing

Pull requests are welcome. For major changes, please open an issue first to discuss what you would like to change.

[![github](https://img.shields.io/badge/github-flutter%20pie%20menu-white)](https://github.com/rasitayaz/flutter-pie-menu)

## Donation

If you find this package useful, please consider donating to support the project.

[![buy me a coffee](https://img.shields.io/badge/buy&nbsp;me&nbsp;a&nbsp;coffee-donate-gold)](https://buymeacoffee.com/rasitayaz)
