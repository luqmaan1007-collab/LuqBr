#include "FootballPlayerCharacter.h"
#include "FootballBall.h"
#include "Components/CapsuleComponent.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/Controller.h"

AFootballPlayerCharacter::AFootballPlayerCharacter()
{
    bReplicates = true;
    SetReplicateMovement(true);
    GetCapsuleComponent()->InitCapsuleSize(38.0f, 92.0f);
    GetCharacterMovement()->MaxWalkSpeed = WalkSpeed;
    GetCharacterMovement()->BrakingDecelerationWalking = 1800.0f;
    GetCharacterMovement()->bOrientRotationToMovement = true;
    bUseControllerRotationYaw = false;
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
    ServerKickBall(ShotImpulse, 0.28f);
}

void AFootballPlayerCharacter::ServerKickBall_Implementation(float Impulse, float Lift)
{
    AFootballBall* Ball = FindNearbyBall();
    if (!Ball) return;
    FVector Direction = GetActorForwardVector() + FVector::UpVector * Lift;
    Ball->Kick(Direction, Impulse);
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
