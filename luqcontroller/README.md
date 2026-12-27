# LuqController

Android landscape football-control UI prototype for PS4/PS5 Remote Play workflows.

## Included
- Two draggable virtual analog sticks.
- Hold-sensitive PASS, SHOOT, SKILLS and SPRINT touch controls.
- FC 25 and FIFA 22-oriented layout.
- PS4 / PS5 selector and immersive landscape screen.

## Important connection limitation
This build is the touchscreen controller interface, not a PlayStation Remote Play client and not a DualSense Bluetooth/HID emulator. Android apps cannot make the official PlayStation Remote Play app accept arbitrary touch events from a separate app, and this project does not yet transmit controller reports to a console. The UI currently reports local press/hold/release state only. Actual console play requires integrating a compatible Remote Play streaming/input engine (for example, a properly licensed and maintained Chiaki/Chiaki-ng integration) or a supported system-level virtual gamepad bridge. Do not treat the PS4/PS5 selector as a connected console.

## Build
Open this folder in Android Studio or run:
`gradle :app:assembleDebug`

APK output:
`app/build/outputs/apk/debug/app-debug.apk`
