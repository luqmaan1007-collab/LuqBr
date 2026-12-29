#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "FootballBall.generated.h"

UCLASS()
class LUQFOOTBALL_API AFootballBall : public AActor
{
    GENERATED_BODY()

public:
    AFootballBall();
    UFUNCTION(BlueprintCallable, Category="Football|Ball")
    void Kick(const FVector& Direction, float Impulse);
    UFUNCTION(BlueprintCallable, Category="Football|Ball")
    void ResetBall(const FVector& NewLocation);

protected:
    UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category="Football|Ball")
    TObjectPtr<class USphereComponent> Collision;
    UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category="Football|Ball")
    TObjectPtr<class UStaticMeshComponent> BallMesh;
};
