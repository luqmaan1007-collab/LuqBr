#pragma once

#include "CoreMinimal.h"
#include "Engine/PrimaryDataAsset.h"
#include "FootballPlayerCard.generated.h"

UENUM(BlueprintType)
enum class EFootballCardRarity : uint8
{
    Common, Rare, Epic, Legendary, Icon, Ultimate
};

UENUM(BlueprintType)
enum class EFootballPosition : uint8
{
    Goalkeeper, LeftBack, CentreBack, RightBack, DefensiveMidfielder,
    CentralMidfielder, AttackingMidfielder, LeftWinger, RightWinger, Striker
};

UCLASS(BlueprintType)
class LUQFOOTBALL_API UFootballPlayerCard : public UPrimaryDataAsset
{
    GENERATED_BODY()

public:
    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category="Card")
    FText PlayerName;
    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category="Card")
    FName FictionalClubId;
    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category="Card")
    FName NationalityCode;
    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category="Card")
    EFootballPosition Position = EFootballPosition::Striker;
    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category="Card")
    EFootballCardRarity Rarity = EFootballCardRarity::Common;
    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category="Card", meta=(ClampMin="1", ClampMax="99"))
    int32 Overall = 60;
    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category="Attributes", meta=(ClampMin="1", ClampMax="99"))
    int32 Pace = 60;
    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category="Attributes", meta=(ClampMin="1", ClampMax="99"))
    int32 Shooting = 60;
    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category="Attributes", meta=(ClampMin="1", ClampMax="99"))
    int32 Passing = 60;
    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category="Attributes", meta=(ClampMin="1", ClampMax="99"))
    int32 Dribbling = 60;
    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category="Attributes", meta=(ClampMin="1", ClampMax="99"))
    int32 Defending = 60;
    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category="Attributes", meta=(ClampMin="1", ClampMax="99"))
    int32 Physical = 60;
    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category="Attributes", meta=(ClampMin="1", ClampMax="5"))
    int32 SkillMoves = 2;
    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category="Attributes", meta=(ClampMin="1", ClampMax="5"))
    int32 WeakFoot = 3;
};
