# DojoMaster
## Curriculum
Resources/Curriculum.json contains exactly 500 sections and 2,500 lessons, five lessons per section. The seven martial-arts paths are Kickboxing, Boxing, Brazilian Jiu-Jitsu, Muay Thai, Taekwondo, Karate, and Martial Arts Fundamentals. The app also includes a Chess Academy starter course and beginner courses in Spanish, French, German, Japanese, Arabic, and Swedish. Lessons include guidance, knowledge checks, answer choices, and topic-specific video searches.
Video links open current YouTube search results rather than fabricated individual URLs. Review instructor qualifications and practise contact techniques only under qualified supervision.
Validate with: python3 scripts/validate_curriculum.py
## iOS build
Requires Xcode 16+ and XcodeGen. Run brew install xcodegen, then cd DojoMaster && xcodegen generate.
## Apple signing
Missing any signing secret results in an unsigned IPA, which cannot be installed on a physical iPhone. With valid credentials the workflow imports the Apple Distribution certificate into a temporary keychain, installs the matching profile, archives with manual signing, and exports an Ad Hoc IPA through Xcode. It does not strip an existing signature or bypass Apple's signing requirements.
Configure Actions secrets IOS_CERTIFICATE_BASE64 (base64 Apple Distribution .p12), IOS_CERTIFICATE_PASSWORD, IOS_PROVISIONING_PROFILE_BASE64 (base64 Ad Hoc profile for com.luqbr.dojomaster), and IOS_TEAM_ID. All credentials and profile identifiers must match.
## Backend
Requires Node.js 20+ and PostgreSQL. Copy backend/.env.example to backend/.env, configure DATABASE_URL and two independent JWT secrets (at least 32 characters), run npm install, apply schema.sql, then npm start. Deploy behind HTTPS.
## Status
Curriculum and local lesson completion are bundled. Backend account/progress endpoints exist, but production cross-device sync still requires deployment and client-side refresh/synchronization integration.


## Open-licensed video training

The Video Training tab searches Wikimedia Commons using its public MediaWiki Action API. It does not require an API key. Results are filtered to video media with recognised CC BY, CC BY-SA, CC0 or public-domain licensing metadata. Each result links to its Commons file page and licence details; check the source page for the full attribution terms before reuse. This is a search-and-watch link to Commons, not a hosted DojoMaster video mirror.

The iOS build uses the XcodeGen resource source phase for the bundled 2,500-lesson curriculum. The interface uses a red-and-white palette with SwiftUI material cards, progress, XP, streaks and lesson hearts.
\n\n## Current feature notes\n\nThe first-launch screen offers login/register and offline guest entry. JWT login uses the existing backend only when an `API_BASE_URL` build setting points to a deployed HTTPS API; no public backend host is currently configured in this repository. Chess and language starter lessons share the lesson progress and XP system. Online chess matchmaking, Trystero peer-to-peer gameplay, server-rated ELO, friend requests, and friend streak syncing still require the multiplayer backend and client integration; they are not represented as working features yet.\n

## Chess Arena and social learning

The Chess & Friends tab includes global rated matchmaking, legal chess move validation, a leaderboard, friend requests, and shared activity streaks. The backend stores accounts, refresh-token hashes, ratings, matches, friends and daily learning activity in PostgreSQL. Chess moves are checked on the server with chess.js; match updates are broadcast over authenticated WebSockets.

The backend applies `backend/schema.sql` at startup. Deploy `backend` with the environment variables documented in [backend/README.md](backend/README.md). Then add the public HTTPS backend origin as the GitHub Actions secret `DOJOMASTER_API_URL`. Until that service is deployed and configured, account login and online multiplayer cannot connect; guest learning still works.

The DojoMaster icon is authored as a hand-coded 32×32 pixel-art SVG (boxing stick figure, chat bubble and chess pawn) and rasterized with nearest-neighbour scaling during the iOS workflow. It is not AI-generated.

CrazyGames is not used as the iOS multiplayer server. Its SDK is a platform integration for games hosted/submitted to CrazyGames; it does not host multiplayer game servers. The native app uses the DojoMaster backend instead.
