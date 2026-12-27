# LuqController

LuqController is an Android landscape touchscreen gamepad prototype that advertises a standard Bluetooth HID gamepad using Android's public `BluetoothHidDevice` API.

## Football controls

- Left virtual stick: left analog movement
- Right virtual stick: right analog / skill direction
- PASS: gamepad button 1 (Cross-style position)
- SHOOT: gamepad button 2 (Circle-style position)
- SPRINT: gamepad button 8 plus right trigger axis, held while pressed
- SKILLS: gamepad button 5 (L1-style position), held while pressed
- PASS, SHOOT, SPRINT and SKILLS send press/release reports. Joystick axes are sent as normalized HID axes.

## Connect to a console

1. Enable Bluetooth on the Android phone.
2. Open LuqController and tap **CONNECT**.
3. Allow the requested Bluetooth permissions and make the phone discoverable.
4. On the console, open Bluetooth accessories and look for **LuqController**.
5. Attempt to pair and test in a controller-compatible menu or game.

The app advertises a **standard Bluetooth HID gamepad**, not a genuine Sony DualSense. The PS5/PS4 may reject generic Bluetooth HID devices or require licensed controller authentication. Console pairing and FC 25 / FIFA 22 gameplay must be tested on real hardware; this repository cannot claim compatibility until that test succeeds.

## Important limitations

- This is not a Remote Play streaming client. The game is displayed on the television connected to the console.
- It does not impersonate Sony's proprietary DualSense identity, security, adaptive triggers, haptics, touchpad, microphone or firmware.
- Bluetooth HID support depends on the Android phone's Bluetooth stack and firmware. Some manufacturers restrict HID Device mode.
- Android can automatically unregister the HID app when it leaves the foreground. Keep LuqController open while using the controller.
- The console may not accept an unlicensed generic Bluetooth gamepad. If it does not appear or pairing is rejected, that is a console compatibility limitation, not something the app can bypass with ordinary Android APIs.

## Build

Open `luqcontroller` in Android Studio or run:

```bash
gradle :app:assembleDebug
```

APK: `app/build/outputs/apk/debug/app-debug.apk`

## License

The LuqController application code in this directory is provided under the MIT License. Android, Kotlin and AndroidX remain subject to their respective licenses.
