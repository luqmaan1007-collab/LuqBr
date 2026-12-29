#include "FootballBall.h"
#include "Components/SphereComponent.h"
#include "Components/StaticMeshComponent.h"
#include "UObject/ConstructorHelpers.h"

AFootballBall::AFootballBall()
{
    bReplicates = true;
    SetReplicateMovement(true);
    Collision = CreateDefaultSubobject<USphereComponent>(TEXT("BallCollision"));
    SetRootComponent(Collision);
    Collision->InitSphereRadius(11.0f);
    Collision->SetCollisionObjectType(ECC_PhysicsBody);
    Collision->SetSimulatePhysics(true);
    Collision->SetEnableGravity(true);
    Collision->SetIsReplicated(true);
    Collision->SetLinearDamping(0.18f);
    Collision->SetAngularDamping(0.12f);
    BallMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("BallMesh"));
    BallMesh->SetupAttachment(Collision);
    static ConstructorHelpers::FObjectFinder<UStaticMesh> BallAsset(TEXT("/Engine/BasicShapes/Sphere.Sphere"));
    if (BallAsset.Succeeded()) BallMesh->SetStaticMesh(BallAsset.Object);
    BallMesh->SetRelativeScale3D(FVector(0.22f));
    BallMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
}

void AFootballBall::Kick(const FVector& Direction, float Impulse)
{
    if (!HasAuthority() || !Collision) return;
    Collision->AddImpulse(Direction.GetSafeNormal() * FMath::Max(0.0f, Impulse), NAME_None, true);
}

void AFootballBall::ResetBall(const FVector& NewLocation)
{
    if (!HasAuthority() || !Collision) return;
    Collision->SetPhysicsLinearVelocity(FVector::ZeroVector);
    Collision->SetPhysicsAngularVelocityInDegrees(FVector::ZeroVector);
    SetActorLocation(NewLocation, false, nullptr, ETeleportType::TeleportPhysics);
}
