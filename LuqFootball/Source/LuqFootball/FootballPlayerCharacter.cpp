#include "FootballPlayerCharacter.h"
#include "FootballBall.h"
#include "Components/CapsuleComponent.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/Controller.h"
#include "GameFramework/SpringArmComponent.h"
#include "Camera/CameraComponent.h"
#include "Components/StaticMeshComponent.h"
#include "UObject/ConstructorHelpers.h"
#include "FootballAIController.h"\n#include "FootballClothWrinkleComponent.h"

AFootballPlayerCharacter::AFootballPlayerCharacter()
{
    ClothWrinkle = CreateDefaultSubobject<UFootballClothWrinkleComponent>(TEXT("ClothWrinkleResponse"));\n    bReplicates = true;
    SetReplicateMovement(true);
    GetCapsuleComponent()->InitCapsuleSize(38.0f, 92.0f);
    GetCharacterMovement()->MaxWalkSpeed = WalkSpeed;
    GetCharacterMovement()->BrakingDecelerationWalking = 1800.0f;
    GetCharacterMovement()->bOrientRotationToMovement = true;
    bUseControllerRotationYaw = false;

    USpringArmComponent* CameraBoom = CreateDefaultSubobject<USpringArmComponent>(TEXT("GameplayCameraBoom"));
    CameraBoom->SetupAttachment(GetRootComponent());
    CameraBoom->TargetArmLength = 1150.0f;
    CameraBoom->SetRelativeRotation(FRotator(-58.0f, 0.0f, 0.0f));
    CameraBoom->bEnableCameraLag = true;
    CameraBoom->CameraLagSpeed = 5.0f;

    UCameraComponent* GameplayCamera = CreateDefaultSubobject<UCameraComponent>(TEXT("GameplayCamera"));
    GameplayCamera->SetupAttachment(CameraBoom);
    GameplayCamera->bUsePawnControlRotation = false;

    static ConstructorHelpers::FObjectFinder<UStaticMesh> BodyMesh(TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));
    static ConstructorHelpers::FObjectFinder<UStaticMesh> HeadMesh(TEXT("/Engine/BasicShapes/Sphere.Sphere"));
    if (BodyMesh.Succeeded())
    {
        UStaticMeshComponent* Body = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("PrototypeBody"));
        Body->SetupAttachment(GetRootComponent());
        Body->SetStaticMesh(BodyMesh.Object);
        Body->SetRelativeLocation(FVector(0.0f, 0.0f, 92.0f));
        Body->SetRelativeScale3D(FVector(0.32f, 0.32f, 0.82f));
        Body->SetCollisionEnabled(ECollisionEnabled::NoCollision);
    }
    if (HeadMesh.Succeeded())
    {
        UStaticMeshComponent* Head = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("PrototypeHead"));
        Head->SetupAttachment(GetRootComponent());
        Head->SetStaticMesh(HeadMesh.Object);
        Head->SetRelativeLocation(FVector(0.0f, 0.0f, 174.0f));
        Head->SetRelativeScale3D(FVector(0.23f));
        Head->SetCollisionEnabled(ECollisionEnabled::NoCollision);
    }
}

void AFootballPlayerCharacter::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)
{
    Super::SetupPlayerInputComponent(PlayerInputComponent);
    PlayerInputComponent->BindAxis("MoveForward", this, &AFootballPlayerCharacter::MoveForward);
    PlayerInputComponent->BindAxis("MoveRight", this, &AFootballPlayerCharacter::MoveRight);
}

void AFootballPlayerCharacter::MoveForward(float Value)
{
    if (Controller && FMath::Abs(Value) > KINDA_SMALL_NUMBER)
        AddMovementInput(FRotationMatrix(Controller->GetControlRotation()).GetScaledAxis(EAxis::X), Value);
}

void AFootballPlayerCharacter::MoveRight(float Value)
{
    if (Controller && FMath::Abs(Value) > KINDA_SMALL_NUMBER)
        AddMovementInput(FRotationMatrix(Controller->GetControlRotation()).GetScaledAxis(EAxis::Y), Value);
}

void AFootballPlayerCharacter::MoveFromTouch(FVector2D Stick)
{
    if (!Controller) return;
    const FVector Forward = FRotationMatrix(Controller->GetControlRotation()).GetUnitAxis(EAxis::X);
    const FVector Right = FRotationMatrix(Controller->GetControlRotation()).GetUnitAxis(EAxis::Y);
    AddMovementInput(Forward, FMath::Clamp(Stick.Y, -1.0f, 1.0f));
    AddMovementInput(Right, FMath::Clamp(Stick.X, -1.0f, 1.0f));
}

void AFootballPlayerCharacter::SetSprinting(bool bEnabled)
{
    GetCharacterMovement()->MaxWalkSpeed = bEnabled ? SprintSpeed : WalkSpeed;
}

AFootballBall* AFootballPlayerCharacter::FindNearbyBall() const
{
    TArray<FOverlapResult> Hits;
    FCollisionQueryParams Params(SCENE_QUERY_STAT(FindFootball), false, this);
    const bool bHit = GetWorld()->OverlapMultiByObjectType(
        Hits, GetActorLocation(), FQuat::Identity,
        FCollisionObjectQueryParams(ECC_PhysicsBody),
        FCollisionShape::MakeSphere(BallReach), Params);
    if (!bHit) return nullptr;

    AFootballBall* BestBall = nullptr;
    float BestDistance = BallReach;
    for (const FOverlapResult& Hit : Hits)
    {
        AFootballBall* Candidate = Cast<AFootballBall>(Hit.GetActor());
        if (!Candidate) continue;
        const float Distance = FVector::DistSquared(GetActorLocation(), Candidate->GetActorLocation());
        if (Distance < FMath::Square(BestDistance))
        {
            BestDistance = FMath::Sqrt(Distance);
            BestBall = Candidate;
        }
    }
    return BestBall;
}

void AFootballPlayerCharacter::PassBall()
{
    ServerKickBall(PassImpulse, 0.10f);
}

void AFootballPlayerCharacter::ShootBall()
{
    BeginShootCharge();
    ReleaseShootCharge();
}

void AFootballPlayerCharacter::BeginShootCharge()
{
    ShootChargeStartedAt = GetWorld() ? GetWorld()->GetTimeSeconds() : -1.0f;
}

void AFootballPlayerCharacter::ReleaseShootCharge()
{
    if (!GetWorld() || ShootChargeStartedAt < 0.0f) return;
    const float HeldFor = FMath::Clamp(GetWorld()->GetTimeSeconds() - ShootChargeStartedAt, 0.0f, 1.8f);
    ShootChargeStartedAt = -1.0f;
    const float Alpha = HeldFor / 1.8f;
    const float Power = FMath::Lerp(ShotImpulse, MaximumChargedShotImpulse, Alpha);
    ServerKickBall(Power, FMath::Lerp(0.18f, 0.42f, Alpha));
}

void AFootballPlayerCharacter::Dribble()
{
    ServerDribble();
}

void AFootballPlayerCharacter::ServerDribble_Implementation()
{
    AFootballBall* Ball = FindNearbyBall();
    if (!Ball) return;
    const FVector Desired = GetActorLocation() + GetActorForwardVector() * 105.0f + FVector(0.0f, 0.0f, 8.0f);
    const FVector Correction = (Desired - Ball->GetActorLocation()).GetClampedToMaxSize(1.0f);
    Ball->Kick(Correction + GetVelocity().GetClampedToMaxSize(0.35f), 150.0f);
}

void AFootballPlayerCharacter::ServerKickBall_Implementation(float Impulse, float Lift)
{
    AFootballBall* Ball = FindNearbyBall();
    if (!Ball) return;
    FVector Direction = GetActorForwardVector() + FVector::UpVector * Lift;
    Ball->Kick(Direction, Impulse);
}

void AFootballPlayerCharacter::EnableAIControl()
{
    AIControllerClass = AFootballAIController::StaticClass();
    AutoPossessAI = EAutoPossessAI::PlacedInWorldOrSpawned;
    SpawnDefaultController();
}

void AFootballPlayerCharacter::Tackle()
{
    ServerTackle();
}

void AFootballPlayerCharacter::ServerTackle_Implementation()
{
    if (UCharacterMovementComponent* Movement = GetCharacterMovement())
    {
        Movement->Velocity += GetActorForwardVector() * 520.0f;
    }
}
