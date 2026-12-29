#pragma once
#include "CoreMinimal.h"
#include "GameFramework/SaveGame.h"
#include "FootballCareerSave.generated.h"
UENUM(BlueprintType)
enum class EFootballTrophyType : uint8 { LeagueTitle,DomesticCup,ContinentalCup,SuperCup,GoldenBoot,PlayerOfTheYear,Promotion,UndefeatedSeason };
USTRUCT(BlueprintType)
struct FFootballClubOffer {
 GENERATED_BODY()
 UPROPERTY(BlueprintReadWrite,SaveGame) FString ClubName;
 UPROPERTY(BlueprintReadWrite,SaveGame) int32 LeagueTier=4;
 UPROPERTY(BlueprintReadWrite,SaveGame) int32 WagePerWeek=250;
 UPROPERTY(BlueprintReadWrite,SaveGame) int32 ContractSeasons=2;
 UPROPERTY(BlueprintReadWrite,SaveGame) int32 MatchesUntilDecision=2;
 UPROPERTY(BlueprintReadWrite,SaveGame) bool bIsPending=true;
};
USTRUCT(BlueprintType)
struct FFootballCareerTrophy {
 GENERATED_BODY()
 UPROPERTY(BlueprintReadWrite,SaveGame) EFootballTrophyType Type=EFootballTrophyType::LeagueTitle;
 UPROPERTY(BlueprintReadWrite,SaveGame) FString Competition;
 UPROPERTY(BlueprintReadWrite,SaveGame) int32 Season=1;
 UPROPERTY(BlueprintReadWrite,SaveGame) FDateTime EarnedAt;
};
UCLASS()
class LUQFOOTBALL_API UFootballCareerSave : public USaveGame {
 GENERATED_BODY()
public:
 UPROPERTY(BlueprintReadWrite,SaveGame) FString PlayerName=TEXT("New Pro");
 UPROPERTY(BlueprintReadWrite,SaveGame) FString CurrentClub=TEXT("Free Agent");
 UPROPERTY(BlueprintReadWrite,SaveGame) FString Position=TEXT("ST");
 UPROPERTY(BlueprintReadWrite,SaveGame) int32 Age=18;
 UPROPERTY(BlueprintReadWrite,SaveGame) int32 Overall=60;
 UPROPERTY(BlueprintReadWrite,SaveGame) int32 Season=1;
 UPROPERTY(BlueprintReadWrite,SaveGame) int32 Appearances=0;
 UPROPERTY(BlueprintReadWrite,SaveGame) int32 Goals=0;
 UPROPERTY(BlueprintReadWrite,SaveGame) int32 Assists=0;
 UPROPERTY(BlueprintReadWrite,SaveGame) int32 CleanSheets=0;
 UPROPERTY(BlueprintReadWrite,SaveGame) int32 TrainingXP=0;
 UPROPERTY(BlueprintReadWrite,SaveGame) int32 TransferValue=50000;
 UPROPERTY(BlueprintReadWrite,SaveGame) TArray<FFootballCareerTrophy> Trophies;
 UPROPERTY(BlueprintReadWrite,SaveGame) TArray<FFootballClubOffer> ClubOffers;
 UPROPERTY(BlueprintReadWrite,SaveGame) int32 MatchesSinceLastOffer=0;
 UPROPERTY(BlueprintReadWrite,SaveGame) int32 CurrentLeagueTier=5;
 UPROPERTY(BlueprintReadWrite,SaveGame) bool bOfflineCareer=true;
 UFUNCTION(BlueprintCallable,Category="LuqFootball|Career") void RecordMatch(int32 GoalsScored,int32 AssistsMade,bool bKeptCleanSheet);
 UFUNCTION(BlueprintCallable,Category="LuqFootball|Career") void AddTrainingXP(int32 Amount);
 UFUNCTION(BlueprintCallable,Category="LuqFootball|Career") void AwardTrophy(EFootballTrophyType Trophy,const FString& CompetitionName);
 UFUNCTION(BlueprintCallable,Category="LuqFootball|Career") void ProcessCareerMatch(int32 GoalsScored,int32 AssistsMade,bool bKeptCleanSheet,int32 MatchRating);
 UFUNCTION(BlueprintCallable,Category="LuqFootball|Career") bool AcceptClubOffer(int32 OfferIndex);
 UFUNCTION(BlueprintCallable,Category="LuqFootball|Career") void RejectClubOffer(int32 OfferIndex);
 UFUNCTION(BlueprintPure,Category="LuqFootball|Career") float GetLeagueAIDifficulty() const;
};