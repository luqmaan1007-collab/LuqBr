#pragma once

#include "CoreMinimal.h"
#include "GameFramework/SaveGame.h"
#include "FootballSquadSave.generated.h"

USTRUCT(BlueprintType)
struct FFootballSquadSlot
{
    GENERATED_BODY()

    UPROPERTY(EditAnywhere, BlueprintReadWrite)
    FPrimaryAssetId PlayerCardId;
    UPROPERTY(EditAnywhere, BlueprintReadWrite)
    int32 ShirtNumber = 0;
    UPROPERTY(EditAnywhere, BlueprintReadWrite)
    FName PositionOverride;
};

UCLASS()
class LUQFOOTBALL_API UFootballSquadSave : public USaveGame
{
    GENERATED_BODY()

public:
    UPROPERTY(SaveGame, BlueprintReadWrite)
    FText ClubName = FText::FromString(TEXT("Luq United"));
    UPROPERTY(SaveGame, BlueprintReadWrite)
    FName Formation = TEXT("4-3-3");
    UPROPERTY(SaveGame, BlueprintReadWrite)
    TArray<FFootballSquadSlot> StartingEleven;
    UPROPERTY(SaveGame, BlueprintReadWrite)
    TArray<FFootballSquadSlot> Substitutes;
    UPROPERTY(SaveGame, BlueprintReadWrite)
    int64 EarnedCoins = 0;
};
