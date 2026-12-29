#include "FootballGameState.h"
#include "Net/UnrealNetwork.h"

void AFootballGameState::AddGoal(int32 TeamIndex)
{
    if (!HasAuthority()) return;
    if (TeamIndex == 0) ++HomeScore;
    else if (TeamIndex == 1) ++AwayScore;
}

void AFootballGameState::GetLifetimeReplicatedProps(TArray<FLifetimeProperty>& OutLifetimeProps) const
{
    Super::GetLifetimeReplicatedProps(OutLifetimeProps);
    DOREPLIFETIME(AFootballGameState, HomeScore);
    DOREPLIFETIME(AFootballGameState, AwayScore);
}
