#pragma once
#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "FootballClothWrinkleComponent.generated.h"
UCLASS(ClassGroup=(LuqFootball),meta=(BlueprintSpawnableComponent))
class LUQFOOTBALL_API UFootballClothWrinkleComponent : public UActorComponent
{
 GENERATED_BODY()
public:
 UFootballClothWrinkleComponent();
 virtual void BeginPlay() override;
 virtual void TickComponent(float DeltaTime,ELevelTick TickType,FActorComponentTickFunction* ThisTickFunction) override;
 UPROPERTY(EditAnywhere,BlueprintReadWrite,Category="Football|Cloth") FName WrinkleParameter=TEXT("WrinkleAmount");
 UPROPERTY(EditAnywhere,BlueprintReadWrite,Category="Football|Cloth") float MovementWrinkleScale=0.0015f;
 UPROPERTY(EditAnywhere,BlueprintReadWrite,Category="Football|Cloth") float AccelerationWrinkleScale=0.00015f;
 UPROPERTY(EditAnywhere,BlueprintReadWrite,Category="Football|Cloth") float MaximumWrinkle=1.0f;
 UFUNCTION(BlueprintCallable,Category="Football|Cloth") void SetClothWrinkleIntensity(float Intensity);
private:
 UPROPERTY() TArray<TObjectPtr<class UMaterialInstanceDynamic>> DynamicMaterials;
 float ManualIntensity=-1.0f;
 FVector PreviousVelocity=FVector::ZeroVector;
 void CreateDynamicMaterials();
};