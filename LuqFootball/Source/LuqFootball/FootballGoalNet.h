#pragma once
#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "FootballGoalNet.generated.h"

class USceneComponent;
class USphereComponent;
UCLASS()
class LUQFOOTBALL_API AFootballGoalNet : public AActor
{
 GENERATED_BODY()
public:
 AFootballGoalNet();
 virtual void BeginPlay() override;
 UPROPERTY(EditAnywhere,BlueprintReadWrite,Category="Football|Net") int32 Rows=9;
 UPROPERTY(EditAnywhere,BlueprintReadWrite,Category="Football|Net") int32 Columns=13;
 UPROPERTY(EditAnywhere,BlueprintReadWrite,Category="Football|Net") float Width=720.0f;
 UPROPERTY(EditAnywhere,BlueprintReadWrite,Category="Football|Net") float Height=260.0f;
 UPROPERTY(EditAnywhere,BlueprintReadWrite,Category="Football|Net") float Depth=180.0f;
 UPROPERTY(EditAnywhere,BlueprintReadWrite,Category="Football|Net") float NodeMass=0.12f;
private:
 UPROPERTY() TObjectPtr<USceneComponent> SceneRoot;
 UPROPERTY() TArray<TObjectPtr<class USphereComponent>> NetNodes;
 void BuildNet();
};