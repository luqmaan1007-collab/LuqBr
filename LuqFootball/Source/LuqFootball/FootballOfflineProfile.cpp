#include "FootballOfflineProfile.h"
#include "Kismet/GameplayStatics.h"
void UFootballOfflineProfile::Initialize(FSubsystemCollectionBase& Collection)
{
 Super::Initialize(Collection);
 LoadCareer();
 LoadSquad();
 if(!Career) { Career=Cast<UFootballCareerSave>(UGameplayStatics::CreateSaveGameObject(UFootballCareerSave::StaticClass())); }
 if(!Squad) { Squad=Cast<UFootballSquadSave>(UGameplayStatics::CreateSaveGameObject(UFootballSquadSave::StaticClass())); }
}
bool UFootballOfflineProfile::SaveCareer()
{
 if(!Career) return false;
 return UGameplayStatics::SaveGameToSlot(Career,CareerSlot,LocalUserIndex);
}
bool UFootballOfflineProfile::LoadCareer()
{
 USaveGame* Loaded=UGameplayStatics::LoadGameFromSlot(CareerSlot,LocalUserIndex);
 Career=Cast<UFootballCareerSave>(Loaded);
 return Career!=nullptr;
}
bool UFootballOfflineProfile::SaveSquad()
{
 if(!Squad) return false;
 return UGameplayStatics::SaveGameToSlot(Squad,SquadSlot,LocalUserIndex);
}
bool UFootballOfflineProfile::LoadSquad()
{
 USaveGame* Loaded=UGameplayStatics::LoadGameFromSlot(SquadSlot,LocalUserIndex);
 Squad=Cast<UFootballSquadSave>(Loaded);
 return Squad!=nullptr;
}
void UFootballOfflineProfile::CreateNewCareer(const FString& NewPlayerName,const FString& NewClubName,const FString& NewPosition)
{
 Career=Cast<UFootballCareerSave>(UGameplayStatics::CreateSaveGameObject(UFootballCareerSave::StaticClass()));
 if(!Career) return;
 Career->PlayerName=NewPlayerName.IsEmpty()?TEXT("New Pro"):NewPlayerName;
 Career->CurrentClub=NewClubName.IsEmpty()?TEXT("Free Agent"):NewClubName;
 Career->Position=NewPosition.IsEmpty()?TEXT("ST"):NewPosition;
 SaveCareer();
}