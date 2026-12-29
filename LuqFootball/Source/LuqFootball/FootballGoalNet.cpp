#include "FootballGoalNet.h"
#include "Components/SceneComponent.h"
#include "Components/SphereComponent.h"
#include "PhysicsEngine/PhysicsConstraintComponent.h"
AFootballGoalNet::AFootballGoalNet()
{
 PrimaryActorTick.bCanEverTick=false;
 bReplicates=true;
 SceneRoot=CreateDefaultSubobject<USceneComponent>(TEXT("NetRoot"));
 SetRootComponent(SceneRoot);
}
void AFootballGoalNet::BeginPlay()
{
 Super::BeginPlay();
 if(HasAuthority()) BuildNet();
}
void AFootballGoalNet::BuildNet()
{
 const int32 R=FMath::Clamp(Rows,3,16), C=FMath::Clamp(Columns,3,20);
 NetNodes.Reserve(R*C);
 for(int32 Y=0;Y<R;++Y)
 {
  for(int32 X=0;X<C;++X)
  {
   USphereComponent* Node=NewObject<USphereComponent>(this);
   Node->SetupAttachment(SceneRoot);
   Node->SetSphereRadius(3.2f);
   Node->SetIsReplicated(true);
   Node->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
   Node->SetCollisionObjectType(ECC_PhysicsBody);
   Node->SetCollisionResponseToAllChannels(ECR_Block);
   Node->SetSimulatePhysics(true);
   Node->SetMassOverrideInKg(NAME_None,NodeMass,true);
   Node->SetLinearDamping(1.8f);
   Node->SetAngularDamping(2.5f);
   Node->SetRelativeLocation(FVector(0.0f,(static_cast<float>(X)/(C-1)-0.5f)*Width,(static_cast<float>(Y)/(R-1))*Height));
   Node->RegisterComponent();
   if(Y==0 || Y==R-1 || X==0 || X==C-1) Node->SetSimulatePhysics(false);
   NetNodes.Add(Node);
  }
 }
 for(int32 Y=0;Y<R;++Y)
 {
  for(int32 X=0;X<C;++X)
  {
   const int32 Index=Y*C+X;
   if(X+1<C)
   {
    UPhysicsConstraintComponent* Link=NewObject<UPhysicsConstraintComponent>(this);
    Link->SetupAttachment(SceneRoot);
    Link->SetRelativeLocation(FVector(0.0f,(static_cast<float>(X+0.5f)/(C-1)-0.5f)*Width,(static_cast<float>(Y)/(R-1))*Height));
    Link->SetIsReplicated(true);
    Link->RegisterComponent();
    Link->SetConstrainedComponents(NetNodes[Index],NAME_None,NetNodes[Index+1],NAME_None);
    Link->SetLinearXLimit(ELinearConstraintMotion::LCM_Limited,8.0f);
    Link->SetLinearYLimit(ELinearConstraintMotion::LCM_Limited,8.0f);
    Link->SetLinearZLimit(ELinearConstraintMotion::LCM_Limited,8.0f);
    Link->SetAngularSwing1Limit(EAngularConstraintMotion::ACM_Locked,0.0f);
    Link->SetAngularSwing2Limit(EAngularConstraintMotion::ACM_Locked,0.0f);
    Link->SetAngularTwistLimit(EAngularConstraintMotion::ACM_Locked,0.0f);
    Link->SetDisableCollision(true);
   }
   if(Y+1<R)
   {
    UPhysicsConstraintComponent* Link=NewObject<UPhysicsConstraintComponent>(this);
    Link->SetupAttachment(SceneRoot);
    Link->SetRelativeLocation(FVector(0.0f,(static_cast<float>(X)/(C-1)-0.5f)*Width,(static_cast<float>(Y+0.5f)/(R-1))*Height));
    Link->RegisterComponent();
    Link->SetConstrainedComponents(NetNodes[Index],NAME_None,NetNodes[Index+C],NAME_None);
    Link->SetLinearXLimit(ELinearConstraintMotion::LCM_Limited,8.0f);
    Link->SetLinearYLimit(ELinearConstraintMotion::LCM_Limited,8.0f);
    Link->SetLinearZLimit(ELinearConstraintMotion::LCM_Limited,8.0f);
    Link->SetAngularSwing1Limit(EAngularConstraintMotion::ACM_Locked,0.0f);
    Link->SetAngularSwing2Limit(EAngularConstraintMotion::ACM_Locked,0.0f);
    Link->SetAngularTwistLimit(EAngularConstraintMotion::ACM_Locked,0.0f);
    Link->SetDisableCollision(true);
   }
  }
 }
}