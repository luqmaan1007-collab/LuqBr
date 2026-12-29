#pragma once

#include "CoreMinimal.h"
#include "AIController.h"
#include "FootballAIController.generated.h"

UCLASS()
class LUQFOOTBALL_API AFootballAIController : public AAIController
{
    GENERATED_BODY()

public:
    AFootballAIController();
    virtual void Tick(float DeltaSeconds) override;
    UFUNCTION(BlueprintCallable,Category="Football|AI") void SetDifficultyMultiplier(float Multiplier);
protected:
    UPROPERTY(EditDefaultsOnly, Category="Football|AI")
    float DecisionRadius = 1500.0f;
    UPROPERTY(EditDefaultsOnly, Category="Football|AI")
    float KickRadius = 155.0f;
    UPROPERTY(EditDefaultsOnly, Category="Football|AI")
    float KickPower = 1450.0f;
    float DecisionCooldown = 0.0f;
    float DifficultyMultiplier = 1.0f;
};
