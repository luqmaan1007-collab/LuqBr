#include "FootballGameMode.h"
#include "FootballGameState.h"
#include "Net/UnrealNetwork.h"

AFootballGameMode::AFootballGameMode()
{
    PrimaryActorTick.bCanEverTick = true;
    GameStateClass = AFootballGameState::StaticClass();
}

void AFootballGameMode::StartMatch()
{
    if (!HasAuthority()) return;
    MatchSeconds = 0.0f;
    bMatchRunning = true;
}

void AFootballGameMode::StopMatch()
{
    if (!HasAuthority()) return;
    bMatchRunning = false;
}

void AFootballGameMode::Tick(float DeltaSeconds)
{
    Super::Tick(DeltaSeconds);
    if (HasAuthority() && bMatchRunning) MatchSeconds += DeltaSeconds;
}

void AFootballGameMode::GetLifetimeReplicatedProps(TArray<FLifetimeProperty>& OutLifetimeProps) const
{
    Super::GetLifetimeReplicatedProps(OutLifetimeProps);
    DOREPLIFETIME(AFootballGameMode, MatchSeconds);
    DOREPLIFETIME(AFootballGameMode, bMatchRunning);
}
