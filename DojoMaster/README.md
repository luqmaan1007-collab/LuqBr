# DojoMaster
## Curriculum
Resources/Curriculum.json contains 500 sections and 2,500 lesson records across the seven martial-arts paths. Football Academy, Chess Academy, and beginner language courses are additional starter paths. Each expanded lesson now presents a 17-question mastery check. This is 500 sections total in the bundled martial-arts file, not 500 sections for every individual course. Lessons include guidance, knowledge checks, answer choices, and topic-specific video searches.
Video links open current YouTube search results rather than fabricated individual URLs. Review instructor qualifications and practise contact techniques only under qualified supervision.
Validate with: python3 scripts/validate_curriculum.py
## iOS build
Requires Xcode 16+ and XcodeGen. Run brew install xcodegen, then cd DojoMaster && xcodegen generate.
## Apple signing
Missing any signing secret results in an unsigned IPA, which cannot be installed on a physical iPhone. With valid credentials the workflow imports the Apple Distribution certificate into a temporary keychain, installs the matching profile, archives with manual signing, and exports an Ad Hoc IPA through Xcode. It does not strip an existing signature or bypass Apple's signing requirements.
Configure Actions secrets IOS_CERTIFICATE_BASE64 (base64 Apple Distribution .p12), IOS_CERTIFICATE_PASSWORD, IOS_PROVISIONING_PROFILE_BASE64 (base64 Ad Hoc profile for com.luqbr.learny with Push Notifications enabled), and IOS_TEAM_ID. All credentials and profile identifiers must match.
## Backend
Requires Node.js 20+ and PostgreSQL. Copy backend/.env.example to backend/.env, configure DATABASE_URL and two independent JWT secrets (at least 32 characters), run npm install, apply schema.sql, then npm start. Deploy behind HTTPS.
## Status
Curriculum and local lesson completion are bundled. Backend account/progress endpoints exist, but production cross-device sync still requires deployment and client-side refresh/synchronization integration.


## Open-licensed video training

The Video Training tab searches Wikimedia Commons using its public MediaWiki Action API. It does not require an API key. Results are filtered to video media with recognised CC BY, CC BY-SA, CC0 or public-domain licensing metadata. Each result links to its Commons file page and licence details; check the source page for the full attribution terms before reuse. This is a search-and-watch link to Commons, not a hosted DojoMaster video mirror.

The iOS build uses the XcodeGen resource source phase for the bundled 2,500-lesson curriculum. The interface uses a glossy red-and-white SwiftUI material design with a selectable dark appearance, progress, XP, streaks, energy and jewel rewards.
\n\n## Current feature notes\n\nThe first-launch screen offers login/register and offline guest entry. JWT login uses the existing backend only when an `API_BASE_URL` build setting points to a deployed HTTPS API; no public backend host is currently configured in this repository. Chess and language starter lessons share the lesson progress and XP system. Online chess matchmaking, friend requests, follower relationships, searchable learner profiles, chess invitations, notifications and friend streak syncing are integrated with the Node/PostgreSQL backend. They require the shared public backend to be deployed and `DOJOMASTER_API_URL` configured.\n

## Chess Arena and social learning

The Chess & Friends tab includes global rated matchmaking, legal chess move validation, a leaderboard, friend requests, and shared activity streaks. The backend stores accounts, refresh-token hashes, ratings, matches, friends and daily learning activity in PostgreSQL. Chess moves are checked on the server with chess.js; match updates are broadcast over authenticated WebSockets.

The backend applies `backend/schema.sql` at startup. Deploy `backend` with the environment variables documented in [backend/README.md](backend/README.md). Then add the public HTTPS backend origin as the GitHub Actions secret `DOJOMASTER_API_URL`. Until that service is deployed and configured, account login and online multiplayer cannot connect; guest learning still works.

The DojoMaster icon is authored as a hand-coded 32×32 pixel-art SVG (boxing stick figure, chat bubble and chess pawn) and rasterized with nearest-neighbour scaling during the iOS workflow. It is not AI-generated.

CrazyGames is not used as the iOS multiplayer server. Its SDK is a platform integration for games hosted/submitted to CrazyGames; it does not host multiplayer game servers. The native app uses the DojoMaster backend instead.


## Firebase setup

Learny now loads its iOS Firebase configuration from `Resources/GoogleService-Info.plist` and uses Firebase Authentication for email/password sign-in. The XcodeGen project includes Firebase Auth and Cloud Firestore.

Before testing account sync:

1. In Firebase Console, open **Authentication → Sign-in method** and enable **Email/Password**.
2. Create a **Cloud Firestore** database.
3. From the repository root, publish the included user-scoped rules with `firebase deploy --only firestore:rules` after installing and logging in to the Firebase CLI.
4. Keep the Firebase project restricted with its security rules. The iOS configuration plist is client configuration, not a service-account credential.

Firestore stores a user's own profile and immutable lesson-completion records. XP and ELO are not trusted as client-authoritative values; secure server-side functions are needed before using them for competitive leaderboards.

## Voice and language learning

Lessons include on-device spoken playback using iOS text-to-speech. The Languages tab includes Swedish, Spanish, French, German, Japanese and Arabic phrase courses. The app language can be switched between English and Swedish in Profile. The current Swedish translation covers the main navigation and common controls; more lesson and screen translations can be added incrementally.

Guided language lessons include phrases and listening practice. A live generative-AI conversation tutor still requires a secured model endpoint and is not enabled yet.

## Chess learning

Chess Academy includes ELO-banded adaptive lesson recommendations. The training rating follows the online rating when available and can be adjusted in the training screen. A full chess-engine opponent with ELO-calibrated live games is not yet included; online matchmaking remains a separate backend feature.


## Deploy Firebase Firestore rules from Terminal

Run these commands from the repository root (the folder containing `firebase.json`):

```sh
npm install -g firebase-tools
firebase login
firebase projects:list
firebase use --add
```

When prompted, select project `studio-1878630589-818dd` and give it the alias `learny`. Then deploy the repository's rules:

```sh
firebase deploy --only firestore:rules
```

Before deploying, create the Cloud Firestore database in Firebase Console → Firestore Database → Create database, and enable Email/Password in Authentication → Sign-in method. The deploy command publishes `firestore.rules`; it does not deploy the iOS app or create AI services.

## Global chess matchmaking deployment

The chess queue now selects the closest ELO opponent worldwide. It starts at ±100 ELO and expands by 50 every 10 seconds up to ±300, considering both players' wait times. To make this global for real players, deploy `backend` as one public HTTPS service with one shared PostgreSQL database, then add its public origin as the GitHub Actions secret `DOJOMASTER_API_URL`. Without that public service and secret, the app cannot connect players across devices or countries.

## Friends, followers and chess invitations

The social screen separates accepted friends from followers. Search accounts by name/email to follow or unfollow them, view follower/following lists, and send a chess invitation directly from a friend row. Incoming chess invitations can be accepted to create a live match or declined. The backend only allows chess invitations between accepted friends; following alone does not grant challenge access.

## Deploy the shared global backend

A Render Blueprint is provided in the repository-root render.yaml. In Render, use New → Blueprint, connect luqmaan1007-collab/LuqBr, and select feat/dojomaster-ios. It provisions the Node API and a persistent PostgreSQL database. The database plan is paid; review Render's current price before deploying. Once provisioned, copy the API's HTTPS URL into GitHub Actions secret DOJOMASTER_API_URL, then rerun the iOS workflow. See DojoMaster/backend/README.md.

## Learner profiles and social notifications

Search learners by display name or email. Search results show an avatar when one is set, selected course titles, follower totals and friend totals. Learners can follow/unfollow or send a friend request directly from a result. Selected courses sync to the backend profile; users can set an avatar URL in Profile or use their Firebase profile photo when one exists.

The PostgreSQL backend stores follower edges and an inbox for friend requests, new followers and chess invitations. The app asks for iOS notification permission, polls the inbox while open, and displays local alerts for newly received items. Chess invitations from accepted friends can be accepted or declined in the Notifications area. Background push delivery is not configured yet; it requires Apple Push Notification service credentials and a push provider.

The backend schema is applied at server startup and adds the profile fields and notification table automatically.

## Camera technique coach

The Coach tab requests camera permission and uses Apple Vision body-pose detection to give basic stance and guard feedback. It checks whether LiDAR-capable hardware is present, but the current pose analysis uses Vision on all supported iPhones; LiDAR depth fusion is not implemented. Camera analysis is a basic training aid and cannot reliably judge every technique, strike, joint angle or safety issue.

Wikimedia Commons results open in an in-app WKWebView HTML5 video player. The app uses the direct media URL returned by Commons; this avoids trying to load a raw MP4/WebM file as an iframe document.


## Football Academy and consistent course artwork

Football Academy is available in course onboarding and course management. Its starter curriculum includes first touch, passing, dribbling, changing direction, shooting, defending, pressing, scanning, communication, warm-ups and fair play. Each lesson can search Wikimedia Commons for reusable video demonstrations and open playable results inside the app's embedded WKWebView video player.

Every course tile, onboarding card, course detail header, course-selection row, and progress row uses the shared StickmanCourseArt illustration. The pose changes for football, boxing, kicking arts and grappling, with a small course-specific badge for other subjects.

## First-run account flow

A new installation starts at the Learny login/register screen. After successful Firebase email/password authentication, the user is taken to course onboarding and must select at least one course before entering the main app. Returning signed-in users go straight to their academy; Firebase keeps the login session. Guest entry is no longer offered.


## Football, quizzes, rewards and video progress

Football Academy is included in onboarding and course exploration with its own stickman artwork, football skill lessons and football-specific Wikimedia video searches. Every course tile and onboarding course card uses the same course-specific stickman illustration system.

Each expanded lesson has a 17-question mastery check. Wrong answers consume one of the learner's 25 starting energy points; completing a lesson awards 25 XP and 10 jewels and restores one energy point. Jewels can be spent on energy refills, a 30-minute double-XP potion and missed-streak restoration, or gifted to accepted friends. A free streak-recovery path is available after completing three lessons. These wallet actions use the PostgreSQL wallet endpoints when the shared backend is deployed.

The in-app Wikimedia player is an HTML5 video element hosted inside an iframe in WKWebView. A video is marked watched only after playback reaches 90%; skipping is optional and is labelled as not watched.

A local reminder is scheduled for 9 PM (three hours before midnight) to help protect the daily streak. It requires notification permission.

## Remote push notifications (APNs through Firebase Cloud Messaging)

The iOS target now includes Firebase Messaging and the APNs entitlement. To enable actual remote push delivery:

1. In Apple Developer, enable the Push Notifications capability for bundle ID `com.luqbr.learny`.
2. Create an APNs authentication key (.p8) and note its Key ID and Apple Team ID.
3. In Firebase Console → Project settings → Cloud Messaging, upload that APNs key for the Learny iOS app.
4. Regenerate the Ad Hoc provisioning profile so it includes the Push Notifications entitlement, then update the existing GitHub signing secrets.
5. On the backend host, set `FIREBASE_SERVICE_ACCOUNT_JSON` to the Firebase service-account JSON for project `studio-1878630589-818dd`. Keep it private; do not commit it.
6. Deploy the backend. The API stores FCM registration tokens and sends remote alerts for new followers, friend requests, chess invitations and jewel gifts.

Local streak reminders do not require APNs. Remote delivery remains inactive until the Apple APNs key is uploaded to Firebase and the backend service-account secret is configured.

## Backend deployment

A Render blueprint is provided at `DojoMaster/backend/render.yaml`. Create the service from that blueprint, set the Firebase service-account secret, and add the resulting HTTPS API URL as the GitHub Actions secret `DOJOMASTER_API_URL`. The backend redeploy workflow uses the secret `RENDER_DEPLOY_HOOK`; without a configured Render service and deploy hook, a real redeploy cannot be initiated from this repository.

## Advertising

Ads are not enabled in this build. A real AdMob app ID and platform-specific ad-unit IDs, SDK integration, consent/privacy disclosures and App Store privacy details are required; placeholder IDs would not serve ads safely or reliably.
