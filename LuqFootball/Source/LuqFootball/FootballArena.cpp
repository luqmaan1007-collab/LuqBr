#include "FootballArena.h"
#include "FootballGoal.h"
#include "Components/StaticMeshComponent.h"
#include "Components/BoxComponent.h"
#include "UObject/ConstructorHelpers.h"

AFootballArena::AFootballArena()
{
    PrimaryActorTick.bCanEverTick = false;
    bReplicates = true;
    static ConstructorHelpers::FObjectFinder<UStaticMesh> PlaneMesh(TEXT("/Engine/BasicShapes/Plane.Plane"));
    static ConstructorHelpers::FObjectFinder<UStaticMesh> CubeMesh(TEXT("/Engine/BasicShapes/Cube.Cube"));
    if (PlaneMesh.Succeeded())
    {
        Pitch = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Pitch"));
        SetRootComponent(Pitch);
        Pitch->SetStaticMesh(PlaneMesh.Object);
        Pitch->SetRelativeScale3D(FVector(52.0f, 36.0f, 1.0f));
        Pitch->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
    }
    if (CubeMesh.Succeeded())
    {
        UStaticMesh* CubeAsset = CubeMesh.Object;
        const auto Add = [this, CubeAsset](const FString& Name, FVector Location, FVector Scale)
        {
            UStaticMeshComponent* Part = CreateDefaultSubobject<UStaticMeshComponent>(FName(*Name));
            Part->SetupAttachment(GetRootComponent());
            Part->SetStaticMesh(CubeAsset);
            Part->SetRelativeLocation(Location);
            Part->SetRelativeScale3D(Scale);
            StadiumGeometry.Add(Part);
        };
        for (int32 End : {-1, 1})
        {
            const float X = End * 2520.0f;
            Add(FString::Printf(TEXT("GoalPostA_%d"), End), FVector(X, -366.0f, 122.0f), FVector(0.12f, 0.12f, 2.44f));
            Add(FString::Printf(TEXT("GoalPostB_%d"), End), FVector(X, 366.0f, 122.0f), FVector(0.12f, 0.12f, 2.44f));
            Add(FString::Printf(TEXT("GoalCrossbar_%d"), End), FVector(X, 0.0f, 244.0f), FVector(0.12f, 7.32f, 0.12f));
        }
        Add(TEXT("StandNorth"), FVector(0.0f, 2050.0f, 220.0f), FVector(55.0f, 4.0f, 4.4f));
        Add(TEXT("StandSouth"), FVector(0.0f, -2050.0f, 220.0f), FVector(55.0f, 4.0f, 4.4f));
        Add(TEXT("StandWest"), FVector(-3100.0f, 0.0f, 220.0f), FVector(4.0f, 40.0f, 4.4f));
        Add(TEXT("StandEast"), FVector(3100.0f, 0.0f, 220.0f), FVector(4.0f, 40.0f, 4.4f));
    }

}

void AFootballArena::BeginPlay()
{
    Super::BeginPlay();
    if (!HasAuthority()) return;
    for (int32 End : {-1, 1})
    {
        FActorSpawnParameters Params;
        Params.Owner = this;
        AFootballGoal* Goal = GetWorld()->SpawnActor<AFootballGoal>(
            AFootballGoal::StaticClass(), GetActorTransform().TransformPosition(FVector(End * 2520.0f, 0.0f, 120.0f)),
            GetActorRotation(), Params);
        if (Goal) Goal->SetScoringTeam(End > 0 ? 0 : 1);
    }
}
