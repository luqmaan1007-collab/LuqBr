#include "FootballCareerSave.h"
void UFootballCareerSave::RecordMatch(int32 G,int32 A,bool bClean){++Appearances;Goals+=FMath::Max(0,G);Assists+=FMath::Max(0,A);CleanSheets+=bClean?1:0;TrainingXP+=10+FMath::Max(0,G)*5+FMath::Max(0,A)*3;}
void UFootballCareerSave::AddTrainingXP(int32 Amount){TrainingXP+=FMath::Max(0,Amount);while(TrainingXP>=100&&Overall<99){TrainingXP-=100;++Overall;TransferValue=FMath::Max(50000,TransferValue+Overall*12500);}}
void UFootballCareerSave::AwardTrophy(EFootballTrophyType Trophy,const FString& CompetitionName){FFootballCareerTrophy E;E.Type=Trophy;E.Competition=CompetitionName;E.Season=Season;E.EarnedAt=FDateTime::UtcNow();Trophies.Add(MoveTemp(E));}
void UFootballCareerSave::ProcessCareerMatch(int32 G,int32 A,bool bClean,int32 MatchRating)
{
 RecordMatch(G,A,bClean);
 ++MatchesSinceLastOffer;
 const int32 Performance=FMath::Clamp(MatchRating,0,100);
 AddTrainingXP(8+Performance/8+FMath::Max(0,G)*3+FMath::Max(0,A)*2);
 for(FFootballClubOffer& Offer:ClubOffers) if(Offer.bIsPending) Offer.MatchesUntilDecision=FMath::Max(0,Offer.MatchesUntilDecision-1);
 const bool bHasActiveOffer=ClubOffers.ContainsByPredicate([](const FFootballClubOffer& O){return O.bIsPending;});
 if(!bHasActiveOffer && MatchesSinceLastOffer>=3 && Performance>=55)
 {
  static const TArray<FString> Clubs={TEXT("Harbor Athletic"),TEXT("Northbridge FC"),TEXT("Capital United"),TEXT("Royal Sporting"),TEXT("Continental City"),TEXT("Elite Dynamo")};
  const int32 Tier=FMath::Clamp(6-(Overall/18),1,5);
  const int32 Index=FMath::Clamp(Tier-1,0,Clubs.Num()-1);
  FFootballClubOffer NewOffer;
  NewOffer.ClubName=Clubs[Index];
  NewOffer.LeagueTier=Tier;
  NewOffer.WagePerWeek=FMath::Max(150,Overall*Overall*4+Performance*20);
  NewOffer.ContractSeasons=2+(Overall/35);
  NewOffer.MatchesUntilDecision=FMath::Clamp(5-(Performance/25),1,4);
  ClubOffers.Add(MoveTemp(NewOffer));
  MatchesSinceLastOffer=0;
 }
}
bool UFootballCareerSave::AcceptClubOffer(int32 OfferIndex)
{
 if(!ClubOffers.IsValidIndex(OfferIndex)) return false;
 FFootballClubOffer& Offer=ClubOffers[OfferIndex];
 if(!Offer.bIsPending || Offer.MatchesUntilDecision>0) return false;
 CurrentClub=Offer.ClubName;
 CurrentLeagueTier=Offer.LeagueTier;
 Offer.bIsPending=false;
 for(int32 I=0;I<ClubOffers.Num();++I) if(I!=OfferIndex) ClubOffers[I].bIsPending=false;
 return true;
}
void UFootballCareerSave::RejectClubOffer(int32 OfferIndex)
{
 if(ClubOffers.IsValidIndex(OfferIndex)) ClubOffers[OfferIndex].bIsPending=false;
}
float UFootballCareerSave::GetLeagueAIDifficulty() const
{
 const float TierDifficulty=1.0f+static_cast<float>(6-FMath::Clamp(CurrentLeagueTier,1,5))*0.22f;
 const float PlayerAdjustment=FMath::Clamp((static_cast<float>(Overall)-65.0f)/180.0f,-0.12f,0.12f);
 return FMath::Clamp(TierDifficulty-PlayerAdjustment,0.8f,2.1f);
}
