#include "FootballGoal.h"
#include "FootballBall.h"
#include "FootballGameState.h"
#include "Components/BoxComponent.h"
#include "Kismet/GameplayStatics.h"

AFootballGoal::AFootballGoal()
{
    bReplicates = true;
    Trigger = CreateDefaultSubobject<UBoxComponent>(TEXT("GoalTrigger"));
    SetRootComponent(Trigger);
    Trigger->SetBoxExtent(FVector(180.0f, 360.0f, 150.0f));
    Trigger->SetCollisionEnabled(ECollisionEnabled::QueryOnly);
    Trigger->SetCollisionObjectType(ECC_WorldDynamic);
    Trigger->SetCollisionResponseToAllChannels(ECR_Ignore);
    Trigger->SetCollisionResponseToChannel(ECC_PhysicsBody, ECR_Overlap);
    Trigger->OnComponentBeginOverlap.AddDynamic(this, &AFootballGoal::OnGoalOverlap);
}

void AFootballGoal::OnGoalOverlap(UPrimitiveComponent*, AActor* OtherActor,
    UPrimitiveComponent*, int32, bool, const FHitResult&)
{
    if (!HasAuthority() || bGoalAlreadyScored || !Cast<AFootballBall>(OtherActor)) return;
    bGoalAlreadyScored = true;
    Trigger->SetCollisionEnabled(ECollisionEnabled::NoCollision);
    if (AFootballGameState* State = GetWorld()->GetGameState<AFootballGameState>())
        State->AddGoal(ScoringTeam);
}
