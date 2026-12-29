#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameStateBase.h"
#include "FootballGameState.generated.h"

UCLASS()
class LUQFOOTBALL_API AFootballGameState : public AGameStateBase
{
    GENERATED_BODY()

public:
    AFootballGameState();
    virtual void Tick(float DeltaSeconds) override;
    void StartMatchClock();
    void StopMatchClock();
    UFUNCTION(BlueprintPure, Category="Football|Match")
    float GetMatchSeconds() const { return MatchSeconds; }
    UFUNCTION(BlueprintCallable, Category="Football|Score")
    void AddGoal(int32 TeamIndex);
    UFUNCTION(BlueprintPure, Category="Football|Score")
    int32 GetHomeScore() const { return HomeScore; }
    UFUNCTION(BlueprintPure, Category="Football|Score")
    int32 GetAwayScore() const { return AwayScore; }

protected:
    UPROPERTY(Replicated, BlueprintReadOnly, Category="Football|Match")
    float MatchSeconds = 0.0f;
    UPROPERTY(Replicated, BlueprintReadOnly, Category="Football|Match")
    bool bMatchRunning = false;
    UPROPERTY(Replicated, BlueprintReadOnly, Category="Football|Score")
    int32 HomeScore = 0;
    UPROPERTY(Replicated, BlueprintReadOnly, Category="Football|Score")
    int32 AwayScore = 0;
    virtual void GetLifetimeReplicatedProps(TArray<FLifetimeProperty>& OutLifetimeProps) const override;
};
