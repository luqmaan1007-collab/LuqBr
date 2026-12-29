#include "FootballClothWrinkleComponent.h"
#include "Components/SkeletalMeshComponent.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "GameFramework/Actor.h"
UFootballClothWrinkleComponent::UFootballClothWrinkleComponent()
{
 PrimaryComponentTick.bCanEverTick=true;
}
void UFootballClothWrinkleComponent::BeginPlay()
{
 Super::BeginPlay();
 CreateDynamicMaterials();
}
void UFootballClothWrinkleComponent::CreateDynamicMaterials()
{
 if(!GetOwner()) return;
 TArray<USkeletalMeshComponent*> Meshes;
 GetOwner()->GetComponents<USkeletalMeshComponent>(Meshes);
 for(USkeletalMeshComponent* Mesh:Meshes)
 {
  for(int32 I=0;I<Mesh->GetNumMaterials();++I)
  {
   UMaterialInstanceDynamic* MID=Mesh->CreateAndSetMaterialInstanceDynamic(I);
   if(MID) DynamicMaterials.Add(MID);
  }
 }
}
void UFootballClothWrinkleComponent::SetClothWrinkleIntensity(float Intensity)
{
 ManualIntensity=FMath::Clamp(Intensity,0.0f,MaximumWrinkle);
 for(UMaterialInstanceDynamic* MID:DynamicMaterials) if(MID) MID->SetScalarParameterValue(WrinkleParameter,ManualIntensity);
}
void UFootballClothWrinkleComponent::TickComponent(float DeltaTime,ELevelTick TickType,FActorComponentTickFunction* ThisTickFunction)
{
 Super::TickComponent(DeltaTime,TickType,ThisTickFunction);
 if(ManualIntensity>=0.0f) return;
 const AActor* Owner=GetOwner();
 if(!Owner) return;
 const FVector Velocity=Owner->GetVelocity();
 const float Speed=Velocity.Size();
 const float Acceleration=(Velocity-PreviousVelocity).Size()/FMath::Max(DeltaTime,0.001f);
 PreviousVelocity=Velocity;
 const float Wrinkle=FMath::Clamp(Speed*MovementWrinkleScale+Acceleration*AccelerationWrinkleScale,0.0f,MaximumWrinkle);
 for(UMaterialInstanceDynamic* MID:DynamicMaterials) if(MID) MID->SetScalarParameterValue(WrinkleParameter,Wrinkle);
}