#include "FootballGameState.h"
#include "Net/UnrealNetwork.h"

AFootballGameState::AFootballGameState()
{
    PrimaryActorTick.bCanEverTick = true;
}

void AFootballGameState::Tick(float DeltaSeconds)
{
    Super::Tick(DeltaSeconds);
    if (HasAuthority() && bMatchRunning) MatchSeconds += DeltaSeconds;
}

void AFootballGameState::StartMatchClock()
{
    if (!HasAuthority()) return;
    MatchSeconds = 0.0f;
    bMatchRunning = true;
}

void AFootballGameState::StopMatchClock()
{
    if (HasAuthority()) bMatchRunning = false;
}

void AFootballGameState::AddGoal(int32 TeamIndex)
{
    if (!HasAuthority()) return;
    if (TeamIndex == 0) ++HomeScore;
    else if (TeamIndex == 1) ++AwayScore;
}

void AFootballGameState::GetLifetimeReplicatedProps(TArray<FLifetimeProperty>& OutLifetimeProps) const
{
    Super::GetLifetimeReplicatedProps(OutLifetimeProps);
    DOREPLIFETIME(AFootballGameState, MatchSeconds);
    DOREPLIFETIME(AFootballGameState, bMatchRunning);
    DOREPLIFETIME(AFootballGameState, HomeScore);
    DOREPLIFETIME(AFootballGameState, AwayScore);
}
