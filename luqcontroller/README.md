# LuqController

Android landscape virtual football controller prototype for PS4/PS5 Remote Play sessions, designed around EA SPORTS FC 25 and FIFA 22.

## Controls
- Left virtual stick: left analog movement
- Right virtual stick: right analog / skill direction
- PASS: Cross
- SHOOT: Circle
- SPRINT: R2 (hold)
- SKILLS: L1 modifier (hold) while using the right stick
- PASS and SHOOT send press and release events so a future transport can preserve hold duration.

## Connection status
This branch currently builds the touchscreen controller UI and normalized input router. It does **not** yet connect to a PlayStation or inject controller events into a Remote Play session. Android apps cannot make arbitrary touchscreen events appear to a PS5 as a DualSense controller by themselves. A real PS4/PS5 Remote Play transport and its supported virtual-gamepad input path must be integrated and tested before FC 25 or FIFA 22 can be controlled. The app deliberately reports this limitation rather than claiming a working console connection.

The intended transport boundary is `ControllerInputRouter`; replace its event callback with an adapter to a compatible Remote Play implementation. Button down/up events must remain paired, and analog axes must be normalized from -1.0 to 1.0.

## Build
Open `luqcontroller` in Android Studio or run:

```bash
gradle :app:assembleDebug
```

APK: `app/build/outputs/apk/debug/app-debug.apk`
