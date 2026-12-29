#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "FootballPlayerCharacter.generated.h"

UCLASS()
class LUQFOOTBALL_API AFootballPlayerCharacter : public ACharacter
{
    GENERATED_BODY()

public:
    AFootballPlayerCharacter();\n    UPROPERTY(VisibleAnywhere,BlueprintReadOnly,Category="Football|Cloth") TObjectPtr<class UFootballClothWrinkleComponent> ClothWrinkle;
    virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;

    UFUNCTION(BlueprintCallable, Category="Football|Controls")
    void MoveFromTouch(FVector2D Stick);
    UFUNCTION(BlueprintCallable, Category="Football|Controls")
    void SetSprinting(bool bEnabled);
    UFUNCTION(BlueprintCallable, Category="Football|Controls")
    void PassBall();
    UFUNCTION(BlueprintCallable, Category="Football|Controls")
    void ShootBall();
    UFUNCTION(BlueprintCallable, Category="Football|Controls")
    void BeginShootCharge();
    UFUNCTION(BlueprintCallable, Category="Football|Controls")
    void ReleaseShootCharge();
    UFUNCTION(BlueprintCallable, Category="Football|Controls")
    void Dribble();
    UFUNCTION(BlueprintCallable, Category="Football|Controls")
    void Tackle();
    void EnableAIControl();

protected:
    UPROPERTY(EditDefaultsOnly, Category="Football|Movement")
    float WalkSpeed = 420.0f;
    UPROPERTY(EditDefaultsOnly, Category="Football|Movement")
    float SprintSpeed = 650.0f;
    UPROPERTY(EditDefaultsOnly, Category="Football|Ball")
    float PassImpulse = 1150.0f;
    UPROPERTY(EditDefaultsOnly, Category="Football|Ball")
    float ShotImpulse = 2200.0f;
    UPROPERTY(EditDefaultsOnly, Category="Football|Ball")
    float BallReach = 190.0f;
    UPROPERTY(EditDefaultsOnly, Category="Football|Ball")
    float MaximumChargedShotImpulse = 3400.0f;
    float ShootChargeStartedAt = -1.0f;

    UFUNCTION(Server, Reliable)
    void ServerKickBall(float Impulse, float Lift);
    UFUNCTION(Server, Reliable)
    void ServerTackle();
    UFUNCTION(Server, Reliable)
    void ServerDribble();
    class AFootballBall* FindNearbyBall() const;
    void MoveForward(float Value);
    void MoveRight(float Value);
};
