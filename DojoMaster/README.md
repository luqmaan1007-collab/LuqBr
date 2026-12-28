# DojoMaster

SwiftUI martial-arts academy for iOS 17+: Kickboxing, Boxing, Brazilian Jiu-Jitsu, Muay Thai, Taekwondo, Karate, and general fundamentals. The app includes chapter paths with beginner/intermediate/advanced labels, knowledge-check lessons, XP, hearts, local progress, favorites, stats, and a profile.

## iOS build

Requires Xcode 16+ and XcodeGen.

    brew install xcodegen
    cd DojoMaster
    xcodegen generate
    open DojoMaster.xcodeproj

Video entries use YouTube search result URLs, not made-up individual video links. Review each instructor and demonstration before training.

## JWT API

Requires Node.js 20+ and PostgreSQL 14+.

    cd DojoMaster/backend
    cp .env.example .env
    npm install
    psql "$DATABASE_URL" -f schema.sql
    npm start

Set DATABASE_URL and two independent JWT secrets (at least 32 characters). Never commit .env. Deploy behind HTTPS with database backups, rate limiting, and a strict CORS allowlist.

Endpoints: POST /auth/register, POST /auth/login, POST /auth/refresh, POST /auth/logout, GET /me, GET /progress, POST /progress/complete, GET/PUT/DELETE /videos/favorites. Passwords use bcrypt cost 12. Access tokens expire in 15 minutes; refresh tokens expire in 30 days, are stored as SHA-256 hashes, and rotate on refresh.

## GitHub Actions

Workflow: .github/workflows/dojomaster-ios.yml. It installs XcodeGen, generates the project, builds for iOS Simulator, builds the device app with code signing disabled, packages Payload/DojoMaster.app into DojoMaster-unsigned.ipa, and uploads the artifact.

An unsigned IPA is only a package; iOS will not install it on a physical iPhone without a valid Apple provisioning profile and signature. This is not a signing bypass.

For a signed Ad Hoc export, configure repository Actions secrets: IOS_CERTIFICATE_BASE64 (base64 .p12), IOS_CERTIFICATE_PASSWORD, IOS_PROVISIONING_PROFILE_BASE64 (base64 .mobileprovision), IOS_TEAM_ID. Use a valid Apple Developer distribution certificate and matching Ad Hoc profile. Keep secrets out of source and logs.

## Scope notes

The included curriculum is a starter educational outline and needs expert instructor review and expansion before public launch. Local guest progress is stored on-device. JWT endpoints provide account-backed progress and favorites, but automatic two-way synchronization, refresh-token lifecycle in the iOS client, and a deployed API endpoint must be completed before claiming cross-device sync is live. API_BASE_URL must be supplied through the app's build configuration before authentication can connect.
