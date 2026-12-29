#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "FootballArena.generated.h"

UCLASS()
class LUQFOOTBALL_API AFootballArena : public AActor
{
    GENERATED_BODY()

public:
    AFootballArena();
    virtual void BeginPlay() override;
protected:
    UPROPERTY(VisibleAnywhere)
    TObjectPtr<class UStaticMeshComponent> Pitch;
    UPROPERTY(VisibleAnywhere)
    TArray<TObjectPtr<class UStaticMeshComponent>> StadiumGeometry;
    void AddBlock(const TCHAR* Name, const FVector& Location, const FVector& Scale);
};
