# Sino Bot

Sino Bot is a Flutter mobile AI-agent host for Android and iOS. It supports user-created agents, Gemini and Ollama model providers, sequential agent delegation, Google/GitHub OAuth connections, MCP Streamable HTTP servers, and Stripe-hosted checkout links.

## AI providers

### Gemini

Users provide their own Google AI Studio API key in Settings. It is stored using platform secure storage (iOS Keychain / Android encrypted storage) and is never committed to this repository. The default model is `gemini-3.5-flash-lite`; change it with `--dart-define=GEMINI_MODEL=...` if another model is available to your API key. Model availability, free quotas and rate limits are controlled by Google. No unlimited free inference is promised.

### Ollama

Sino Bot does not host models. Connect to an Ollama server reachable from the device and download models there. The app discovers models using `/api/tags`, selects a model based on the task name, and calls `/api/chat`. Use a trusted HTTPS endpoint for production; do not expose an unauthenticated Ollama port publicly.

## Agents

Users can create agents with their own name, role, description and instructions. The team runner delegates a task to agents sequentially in the foreground and combines their responses. Agent profiles are stored locally. Chat history currently remains in memory for the active app session; there is no remote sync or background execution service.

## Google and GitHub OAuth

Native authorization uses AppAuth authorization-code flow with PKCE. Access and refresh tokens are stored in platform secure storage.

Build with public OAuth client identifiers (not client secrets):

```bash
flutter run \
  --dart-define=GOOGLE_OAUTH_CLIENT_ID=YOUR_GOOGLE_NATIVE_CLIENT_ID \
  --dart-define=GITHUB_OAUTH_CLIENT_ID=YOUR_GITHUB_OAUTH_APP_CLIENT_ID
```

Register the redirect URI `com.luqbr.sinobot://oauthredirect` with the identity provider and configure matching Android/iOS native OAuth clients. Google consent requests profile, email, Gmail read/send and Calendar events scopes. GitHub requests read:user, user:email and repo scopes. Google/GitHub client registration and any provider verification or restricted-scope review must be completed in the respective developer consoles before public release.

## MCP servers

The Connections & tools screen accepts HTTPS MCP Streamable HTTP endpoints and optional bearer tokens. It performs the initialize handshake, lists tools and allows a user to invoke a tool after reviewing its JSON arguments. MCP endpoint bearer tokens are stored in secure storage. The mobile client discovers MCP protected-resource and authorization-server metadata, performs authorization-code PKCE using a client ID supplied by the user, and stores the access token in secure storage. Agents can select connected MCP tools using a structured plan; every call is shown to the user for approval before execution. The current mobile transport supports remote Streamable HTTP tool listing and calls; it does not launch local stdio processes or expose MCP prompts/resources. Validate interoperability with each target MCP server before production rollout.

## Stripe checkout

Sino Bot opens a real Stripe-hosted Checkout page using a Payment Link that the app owner configures in Settings. Create a Payment Link in the Stripe Dashboard and paste its `https://buy.stripe.com/...` URL into Sino Bot. This requires a Stripe account and a configured product/price. The link is a static hosted checkout; it does not create dynamic carts or PaymentIntents. No Stripe secret key is stored in the app.

Stripe is suitable for external physical goods and services. Digital subscriptions/features consumed in the iOS app must follow the current App Store rules and generally use StoreKit in-app purchases; Google Play Billing rules also apply. A Payment Link is not a substitute for in-app purchase compliance. Stripe's mobile guidance: https://support.stripe.com/questions/ios-app-guidelines-for-selling-digital-goods-and-services

## Native projects and builds

The GitHub Actions workflow generates Android and iOS runner projects, configures the AppAuth redirect scheme, commits the native runner folders to this branch, runs Dart analysis and tests, then builds an Android APK and an unsigned iOS IPA on macOS.

The unsigned IPA is for installation/signing workflows only. App Store distribution requires Apple Developer signing credentials, provisioning profiles, bundle ID registration and App Store Connect setup. No signing certificates or provisioning profiles are included.

For local builds:

```bash
cd SinoBot
flutter create --org com.luqbr --project-name sino_bot --platforms=android,ios .
flutter pub get
python3 scripts/configure_platforms.py
flutter analyze
flutter test
flutter build apk --release
flutter build ipa --release --no-codesign
```

Set `GOOGLE_OAUTH_CLIENT_ID` and `GITHUB_OAUTH_CLIENT_ID` with `--dart-define` for OAuth-enabled builds.

## Public-release requirements

Before publishing, configure the OAuth clients, verify Google's sensitive/restricted scopes and consent screen, create the Stripe Payment Link, provide a privacy policy and terms, complete store disclosures, and test sign-in, token expiry, account revocation, payment completion/cancellation, and MCP server trust boundaries on real devices.

The app does not contain a hosted backend. Consequently it does not provide cloud-scheduled agents, cross-device chat sync, server-side payment fulfilment/webhooks, or shared API-key proxying. Purchases, outbound messages, account changes and destructive MCP tools require human review.