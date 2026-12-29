#pragma once
#include "CoreMinimal.h"
#include "Kismet/BlueprintFunctionLibrary.h"
#include "FootballCareerLibrary.generated.h"
class UFootballCareerSave;
UCLASS()
class LUQFOOTBALL_API UFootballCareerLibrary : public UBlueprintFunctionLibrary
{
 GENERATED_BODY()
public:
 UFUNCTION(BlueprintCallable,Category="LuqFootball|Career")
 static UFootballCareerSave* LoadOrCreateOfflineCareer(const FString& SlotName="LuqFootballCareer",int32 UserIndex=0);
 UFUNCTION(BlueprintCallable,Category="LuqFootball|Career")
 static bool SaveOfflineCareer(UFootballCareerSave* Career,const FString& SlotName="LuqFootballCareer",int32 UserIndex=0);
 UFUNCTION(BlueprintCallable,Category="LuqFootball|Career")
 static UFootballCareerSave* RecordOfflineCareerMatch(UFootballCareerSave* Career,int32 Goals,int32 Assists,bool bCleanSheet,int32 MatchRating,const FString& SlotName="LuqFootballCareer",int32 UserIndex=0);
};