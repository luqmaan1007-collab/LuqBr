# Offline career and cloth response

## Offline career
Career data is stored locally through Unreal SaveGame slots. LoadOrCreateOfflineCareer creates or loads a local career; RecordOfflineCareerMatch updates match statistics, XP and saves progress. No login, network connection or remote backend is required for these local career save operations.

The current match GameMode already spawns a local AI opponent. The career save tracks a league tier and exposes an AI difficulty multiplier: higher divisions increase the multiplier. The AI controller exposes its gameplay decisions, but league difficulty still needs to be wired into the match setup and tuned against real gameplay. Career UI, player selection, match result capture and full season scheduling remain to be built.

Club offers are generated after a minimum run of good performances, have a multi-match negotiation wait, and can be accepted or rejected once ready. This is a lightweight fictional career prototype, not a complete transfer market simulation.

## Cloth wrinkles
UFootballClothWrinkleComponent creates dynamic material instances for skeletal mesh materials and drives a WrinkleAmount scalar from movement speed and acceleration. Character clothing materials must implement that scalar and use wrinkle normal/detail maps or an authored wrinkle shader. A proper skeletal character mesh and Chaos Cloth assets are still required; no fabric asset or wrinkle texture is included by this code alone.
