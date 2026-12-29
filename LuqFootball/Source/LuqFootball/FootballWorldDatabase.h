#pragma once
#include "CoreMinimal.h"
#include "Kismet/BlueprintFunctionLibrary.h"
#include "FootballWorldDatabase.generated.h"
USTRUCT(BlueprintType)
struct FFootballGeneratedPlayer {
 GENERATED_BODY()
 UPROPERTY(BlueprintReadOnly) FString FullName;
 UPROPERTY(BlueprintReadOnly) int32 ShirtNumber=1;
 UPROPERTY(BlueprintReadOnly) int32 Overall=65;
 UPROPERTY(BlueprintReadOnly) int32 Pace=65;
 UPROPERTY(BlueprintReadOnly) int32 Shooting=60;
 UPROPERTY(BlueprintReadOnly) int32 Passing=60;
 UPROPERTY(BlueprintReadOnly) int32 Dribbling=60;
 UPROPERTY(BlueprintReadOnly) int32 Defending=55;
 UPROPERTY(BlueprintReadOnly) int32 Physical=60;
 UPROPERTY(BlueprintReadOnly) FString Position;
};
USTRUCT(BlueprintType)
struct FFootballGeneratedTeam {
 GENERATED_BODY()
 UPROPERTY(BlueprintReadOnly) int32 TeamId=0;
 UPROPERTY(BlueprintReadOnly) FString Name;
 UPROPERTY(BlueprintReadOnly) FString Country;
 UPROPERTY(BlueprintReadOnly) int32 Rating=65;
 UPROPERTY(BlueprintReadOnly) TArray<FFootballGeneratedPlayer> Squad;
};
UCLASS()
class LUQFOOTBALL_API UFootballWorldDatabase : public UBlueprintFunctionLibrary {
 GENERATED_BODY()
public:
 UFUNCTION(BlueprintCallable, Category="LuqFootball|World")
 static TArray<FFootballGeneratedTeam> GenerateWorldTeams(int32 Seed=20261229, int32 TeamCount=300, int32 SquadSize=23);
 UFUNCTION(BlueprintCallable, Category="LuqFootball|World")
 static FString GetDatabaseDescription();
};