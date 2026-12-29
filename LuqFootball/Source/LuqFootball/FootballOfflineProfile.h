#pragma once
#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "FootballCareerSave.h"
#include "FootballSquadSave.h"
#include "FootballOfflineProfile.generated.h"

UCLASS()
class LUQFOOTBALL_API UFootballOfflineProfile : public UGameInstanceSubsystem
{
 GENERATED_BODY()
public:
 virtual void Initialize(FSubsystemCollectionBase& Collection) override;
 UFUNCTION(BlueprintCallable,Category="LuqFootball|Offline") bool SaveCareer();
 UFUNCTION(BlueprintCallable,Category="LuqFootball|Offline") bool LoadCareer();
 UFUNCTION(BlueprintCallable,Category="LuqFootball|Offline") bool SaveSquad();
 UFUNCTION(BlueprintCallable,Category="LuqFootball|Offline") bool LoadSquad();
 UFUNCTION(BlueprintCallable,Category="LuqFootball|Offline") void CreateNewCareer(const FString& PlayerName,const FString& ClubName,const FString& Position);
 UFUNCTION(BlueprintPure,Category="LuqFootball|Offline") UFootballCareerSave* GetCareer() const { return Career; }
 UFUNCTION(BlueprintPure,Category="LuqFootball|Offline") UFootballSquadSave* GetSquad() const { return Squad; }
 UFUNCTION(BlueprintPure,Category="LuqFootball|Offline") bool IsOfflineSinglePlayer() const { return true; }
 UFUNCTION(BlueprintPure,Category="LuqFootball|Offline") FString GetOfflineStatus() const { return TEXT("Offline single-player ready. Career and squad data are stored on this device."); }
private:
 UPROPERTY() TObjectPtr<UFootballCareerSave> Career;
 UPROPERTY() TObjectPtr<UFootballSquadSave> Squad;
 FString CareerSlot = TEXT("LuqFootball_Career");
 FString SquadSlot = TEXT("LuqFootball_Squad");
 int32 LocalUserIndex = 0;
};