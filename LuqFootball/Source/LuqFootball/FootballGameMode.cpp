#include "FootballGameMode.h"
#include "FootballGameState.h"
#include "FootballArena.h"
#include "FootballBall.h"
#include "FootballPlayerCharacter.h"\n#include "FootballAIController.h"\n#include "FootballCareerLibrary.h"\n#include "FootballCareerSave.h"
#include "GameFramework/PlayerStart.h"

AFootballGameMode::AFootballGameMode()
{
    GameStateClass = AFootballGameState::StaticClass();
    DefaultPawnClass = AFootballPlayerCharacter::StaticClass();
}

void AFootballGameMode::BeginPlay()
{
    Super::BeginPlay();
    if (!HasAuthority()) return;

    GetWorld()->SpawnActor<AFootballArena>(AFootballArena::StaticClass(), FVector::ZeroVector, FRotator::ZeroRotator);

    FActorSpawnParameters SpawnParams;
    SpawnParams.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AdjustIfPossibleButAlwaysSpawn;
    GetWorld()->SpawnActor<AFootballBall>(AFootballBall::StaticClass(), FVector(0.0f, 0.0f, 35.0f), FRotator::ZeroRotator, SpawnParams);
    GetWorld()->SpawnActor<APlayerStart>(APlayerStart::StaticClass(), FVector(-850.0f, 0.0f, 100.0f), FRotator(0.0f, 0.0f, 0.0f), SpawnParams);

    AFootballPlayerCharacter* AIPlayer = GetWorld()->SpawnActor<AFootballPlayerCharacter>(
        AFootballPlayerCharacter::StaticClass(), FVector(850.0f, 0.0f, 100.0f), FRotator(0.0f, 180.0f, 0.0f), SpawnParams);
    if (AIPlayer)\n    {\n        AIPlayer->EnableAIControl();\n        if (AFootballAIController* AIController = Cast<AFootballAIController>(AIPlayer->GetController()))\n        {\n            UFootballCareerSave* Career = UFootballCareerLibrary::LoadOrCreateOfflineCareer();\n            if (Career) AIController->SetDifficultyMultiplier(Career->GetLeagueAIDifficulty());\n        }\n    }
    StartMatch();
}

void AFootballGameMode::StartMatch()
{
    if (!HasAuthority()) return;
    if (AFootballGameState* State = GetWorld()->GetGameState<AFootballGameState>()) State->StartMatchClock();
}

void AFootballGameMode::StopMatch()
{
    if (!HasAuthority()) return;
    if (AFootballGameState* State = GetGameState<AFootballGameState>()) State->StopMatchClock();
}

float AFootballGameMode::GetMatchSeconds() const
{
    const AFootballGameState* State = GetGameState<AFootballGameState>();
    return State ? State->GetMatchSeconds() : 0.0f;
}
