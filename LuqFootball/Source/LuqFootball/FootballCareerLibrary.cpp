#include "FootballCareerLibrary.h"
#include "FootballCareerSave.h"
#include "Kismet/GameplayStatics.h"
UFootballCareerSave* UFootballCareerLibrary::LoadOrCreateOfflineCareer(const FString& SlotName,int32 UserIndex)
{
 if(UGameplayStatics::DoesSaveGameExist(SlotName,UserIndex))
 {
  if(UFootballCareerSave* Existing=Cast<UFootballCareerSave>(UGameplayStatics::LoadGameFromSlot(SlotName,UserIndex))) return Existing;
 }
 UFootballCareerSave* NewCareer=Cast<UFootballCareerSave>(UGameplayStatics::CreateSaveGameObject(UFootballCareerSave::StaticClass()));
 if(NewCareer) UGameplayStatics::SaveGameToSlot(NewCareer,SlotName,UserIndex);
 return NewCareer;
}
bool UFootballCareerLibrary::SaveOfflineCareer(UFootballCareerSave* Career,const FString& SlotName,int32 UserIndex)
{
 return Career && UGameplayStatics::SaveGameToSlot(Career,SlotName,UserIndex);
}
UFootballCareerSave* UFootballCareerLibrary::RecordOfflineCareerMatch(UFootballCareerSave* Career,int32 Goals,int32 Assists,bool bCleanSheet,int32 MatchRating,const FString& SlotName,int32 UserIndex)
{
 if(!Career) Career=LoadOrCreateOfflineCareer(SlotName,UserIndex);
 if(!Career) return nullptr;
 Career->ProcessCareerMatch(Goals,Assists,bCleanSheet,MatchRating);
 SaveOfflineCareer(Career,SlotName,UserIndex);
 return Career;
}