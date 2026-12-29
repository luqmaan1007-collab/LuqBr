#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "FootballGoal.generated.h"

UCLASS()
class LUQFOOTBALL_API AFootballGoal : public AActor
{
    GENERATED_BODY()

public:
    AFootballGoal();
    void SetScoringTeam(int32 TeamIndex) { ScoringTeam = FMath::Clamp(TeamIndex, 0, 1); }
protected:
    UPROPERTY(VisibleAnywhere)
    TObjectPtr<class UBoxComponent> Trigger;
    bool bGoalAlreadyScored = false;
    UPROPERTY(EditAnywhere, Category="Football|Goal", meta=(ClampMin="0", ClampMax="1"))
    int32 ScoringTeam = 0;
    UFUNCTION()
    void OnGoalOverlap(UPrimitiveComponent* Overlapped, AActor* OtherActor,
        UPrimitiveComponent* OtherComponent, int32 OtherBodyIndex, bool bFromSweep,
        const FHitResult& SweepResult);
};
