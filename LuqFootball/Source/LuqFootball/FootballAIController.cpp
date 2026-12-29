#include "FootballAIController.h"
#include "FootballBall.h"
#include "FootballPlayerCharacter.h"
#include "Kismet/GameplayStatics.h"

AFootballAIController::AFootballAIController()
{
    PrimaryActorTick.bCanEverTick = true;
}

void AFootballAIController::SetDifficultyMultiplier(float Multiplier)\n{\n    DifficultyMultiplier = FMath::Clamp(Multiplier, 0.75f, 2.25f);\n}\n\nvoid AFootballAIController::Tick(float DeltaSeconds)
{
    Super::Tick(DeltaSeconds);
    if (!HasAuthority()) return;
    APawn* ControlledPawn = GetPawn();
    if (!ControlledPawn) return;

    DecisionCooldown -= DeltaSeconds;
    if (DecisionCooldown > 0.0f) return;
    DecisionCooldown = 0.12f / DifficultyMultiplier;

    TArray<AActor*> Balls;
    UGameplayStatics::GetAllActorsOfClass(GetWorld(), AFootballBall::StaticClass(), Balls);
    AFootballBall* Ball = nullptr;
    float NearestSquared = FMath::Square(DecisionRadius);
    for (AActor* Actor : Balls)
    {
        const float Distance = FVector::DistSquared(ControlledPawn->GetActorLocation(), Actor->GetActorLocation());
        if (Distance < NearestSquared)
        {
            NearestSquared = Distance;
            Ball = Cast<AFootballBall>(Actor);
        }
    }
    if (!Ball) return;

    const FVector ToBall = Ball->GetActorLocation() - ControlledPawn->GetActorLocation();
    const float Distance = ToBall.Size();
    if (Distance > KickRadius)
    {
        ControlledPawn->AddMovementInput(ToBall.GetSafeNormal(), FMath::Clamp(0.65f + DifficultyMultiplier * 0.16f, 0.0f, 1.0f));
        return;
    }

    const FVector Forward = ControlledPawn->GetActorForwardVector();
    Ball->Kick((Forward + FVector::UpVector * 0.16f).GetSafeNormal(), KickPower * DifficultyMultiplier);
}
