#include "FootballGameMode.h"
#include "FootballGameState.h"
#include "FootballArena.h"
#include "FootballBall.h"
#include "FootballPlayerCharacter.h"
#include "GameFramework/PlayerStart.h"
#include "FootballAIController.h"
#include "Net/UnrealNetwork.h"

AFootballGameMode::AFootballGameMode()
{
    PrimaryActorTick.bCanEverTick = true;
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
    if (AIPlayer)
    {
        AIPlayer->AIControllerClass = AFootballAIController::StaticClass();
        AIPlayer->AutoPossessAI = EAutoPossessAI::PlacedInWorldOrSpawned;
        AIPlayer->SpawnDefaultController();
    }
    StartMatch();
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
