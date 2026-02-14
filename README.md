# OpenTyrian2000 iOS Port

This directory contains the Xcode project for building OpenTyrian2000 on iOS.

## Building

The SDL2.xcframework is already included in the `Frameworks/` directory (built from SDL2 v2.32.10).

1. Open `ios/OpenTyrian2000.xcodeproj` in Xcode
2. Select your development team in Signing & Capabilities
3. Build and run on your device or simulator

## Game Data

The Tyrian 2000 game data files are bundled from the `tyrian2000/` directory at the project root. These files are included in the app bundle automatically.

## Touch Controls

SDL2 automatically maps touch events to mouse events:
- **Tap** = Mouse click (for menu navigation)
- **Drag** = Mouse movement (for controlling the ship)

For gameplay, the existing mouse aiming support provides basic playability. The ship follows your finger position on the screen.

## Project Structure

```
ios/
├── OpenTyrian2000.xcodeproj/    # Xcode project
├── OpenTyrian2000/
│   ├── ios_main.m               # iOS entry point
│   ├── Info.plist               # App configuration
│   └── Assets.xcassets/         # App icons
├── Frameworks/
│   └── SDL2.xcframework/        # SDL2 for iOS (device + simulator)
└── README.md
```

## Code Changes for iOS

The following source files were modified:

- **`src/file.c`** - Added iOS bundle path support via `SDL_GetBasePath()` to find game data in the app bundle
- **`src/config.c`** - Added iOS save location via `SDL_GetPrefPath()` for proper Documents directory saves

## Notes

- iOS 14.0+ deployment target
- Landscape-only orientation (matching the 320x200 VGA aspect ratio)
- Idle timer is disabled to prevent screen dimming during gameplay
- Audio session is configured for game playback
- Save files are stored in the app's Documents directory
- Network functionality is disabled (no SDL2_net dependency)

## Architecture

The port uses SDL2's native iOS support which handles:
- Metal/OpenGL ES rendering
- Touch-to-mouse input mapping
- Audio session management
- Application lifecycle

The C codebase (49 source files) compiles directly with minimal modifications using the `TARGET_IOS=1` preprocessor definition.
