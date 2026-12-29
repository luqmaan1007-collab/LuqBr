# Sino Bot

Sino Bot is a Flutter starter app for Android and iOS. It includes user-created agents, an automatic Gemini/Ollama model router, sequential multi-agent task delegation, a plugin catalogue and local settings.

## Included now

- Flutter application shell for Android and iOS.
- Create personal agents with a name, avatar, description and custom instructions.
- Chat with the selected agent.
- Run a task through the user's agents in sequence and collect their results.
- Automatic provider selection: Gemini when configured; otherwise an available Ollama model. If Gemini fails and Ollama is reachable, the router falls back to Ollama.
- Ollama model discovery through `/api/tags` and basic task-aware model name selection.
- Plugin catalogue and per-device enabled state.
- Agent profiles, plugin toggles and Ollama endpoint saved locally.

## Zero-cost and hosting limits

Sino Bot does not include or host an AI model. Ollama must already be running on a computer or server the phone can reach. The phone app only calls its HTTP API. A model must be downloaded in Ollama separately.

Gemini API free-tier access is subject to Google's changing model availability, rate limits and quotas. Unlimited free inference is not guaranteed. Sino Bot does not silently use a paid model.

A public mobile app cannot safely contain a shared Gemini API key because users can extract keys from an APK/IPA. For private testing, pass a key at build time. For a public release, use a secured backend with quotas and abuse protection, or have each user supply their own key. This repository intentionally contains no API key and no hosted inference backend.

## Configure Gemini for a private test build

From this directory:

```bash
flutter pub get
flutter run --dart-define=GEMINI_API_KEY=YOUR_GOOGLE_AI_STUDIO_KEY
```

Override the model with `--dart-define=GEMINI_MODEL=gemini-2.5-flash`. Confirm the exact model and free-tier availability in Google AI Studio before building.

## Connect Ollama

1. Install Ollama on a computer you control and download at least one model.
2. Start the Ollama service and make it reachable on your local network.
3. In Sino Bot, open Settings → Ollama connection and enter the server URL, for example `http://192.168.1.20:11434`.
4. Sino Bot discovers installed models using `/api/tags` and chooses one based on the task.

For Android Emulator, the host computer is commonly reachable at `http://10.0.2.2:11434`. For a physical phone, use the computer's LAN IP and configure Ollama/network access appropriately. iOS and Android may restrict cleartext HTTP; for production use HTTPS or carefully scoped development network exceptions. Do not expose an unauthenticated Ollama port to the public internet.

## Build

Install Flutter 3.24 or newer:

```bash
cd SinoBot
flutter pub get
flutter analyze
flutter run
```

Android APK:

```bash
flutter build apk --release --dart-define=GEMINI_API_KEY=YOUR_KEY
```

iOS (requires macOS and Xcode):

```bash
flutter build ios --release --dart-define=GEMINI_API_KEY=YOUR_KEY
```

If native runner folders are not present, generate them with:

```bash
flutter create --platforms=android,ios .
```

## Remaining integration work

The plugin catalogue is currently a UI and permission-selection foundation, not completed OAuth integrations. Real Gmail, Calendar, GitHub, shopping, browser automation and MCP tools need provider-specific authentication, secure token storage, tool schemas and execution adapters. The team runner currently delegates sequentially in the foreground; it does not spawn autonomous background workers.

Purchases, payments, outbound messages, account changes and destructive operations must require explicit user confirmation. Never treat a model response as proof that an external action occurred.
