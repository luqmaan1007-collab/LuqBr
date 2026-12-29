#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "FootballGameMode.generated.h"

UCLASS()
class LUQFOOTBALL_API AFootballGameMode : public AGameModeBase
{
    GENERATED_BODY()

public:
    AFootballGameMode();
    virtual void BeginPlay() override;
    UFUNCTION(BlueprintCallable, Category="Football|Match")
    void StartMatch();
    UFUNCTION(BlueprintCallable, Category="Football|Match")
    void StopMatch();
    UFUNCTION(BlueprintPure, Category="Football|Match")
    float GetMatchSeconds() const { return MatchSeconds; }

protected:
    virtual void Tick(float DeltaSeconds) override;
    UPROPERTY(Replicated, BlueprintReadOnly, Category="Football|Match")
    float MatchSeconds = 0.0f;
    UPROPERTY(Replicated, BlueprintReadOnly, Category="Football|Match")
    bool bMatchRunning = false;
    virtual void GetLifetimeReplicatedProps(TArray<FLifetimeProperty>& OutLifetimeProps) const override;
};
