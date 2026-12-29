#include "FootballWorldDatabase.h"
#include "Math/RandomStream.h"
TArray<FFootballGeneratedTeam> UFootballWorldDatabase::GenerateWorldTeams(int32 Seed,int32 TeamCount,int32 SquadSize) {
 static const TArray<FString> First={TEXT("Liam"),TEXT("Noah"),TEXT("Oliver"),TEXT("Elijah"),TEXT("Mateo"),TEXT("Lucas"),TEXT("Leo"),TEXT("Elias"),TEXT("Amir"),TEXT("Adam"),TEXT("Theo"),TEXT("Hugo"),TEXT("Oscar"),TEXT("Alexander"),TEXT("Isak"),TEXT("Emil"),TEXT("Milan"),TEXT("Yusuf"),TEXT("Daniel"),TEXT("Gabriel"),TEXT("Samuel"),TEXT("David"),TEXT("Rafael"),TEXT("Nico"),TEXT("Jamal"),TEXT("Kai"),TEXT("Enzo"),TEXT("Ibrahim"),TEXT("Victor"),TEXT("Benjamin"),TEXT("Aiden"),TEXT("Finn")};
 static const TArray<FString> Last={TEXT("Andersson"),TEXT("Johansson"),TEXT("Nilsson"),TEXT("Berg"),TEXT("Lind"),TEXT("Karlsson"),TEXT("Svensson"),TEXT("Silva"),TEXT("Santos"),TEXT("Costa"),TEXT("Garcia"),TEXT("Martinez"),TEXT("Lopez"),TEXT("Rodriguez"),TEXT("Muller"),TEXT("Schmidt"),TEXT("Weber"),TEXT("Fischer"),TEXT("Dubois"),TEXT("Moreau"),TEXT("Laurent"),TEXT("Rossi"),TEXT("Romano"),TEXT("Bianchi"),TEXT("Conti"),TEXT("Kowalski"),TEXT("Nowak"),TEXT("Petrov"),TEXT("Ivanov"),TEXT("Hassan"),TEXT("Rahman"),TEXT("Khan"),TEXT("Olsen"),TEXT("Hansen"),TEXT("Nielsen")};
 static const TArray<FString> Prefix={TEXT("Royal"),TEXT("United"),TEXT("City"),TEXT("Athletic"),TEXT("Sporting"),TEXT("Dynamo"),TEXT("Racing"),TEXT("Olympic"),TEXT("Northern"),TEXT("Eastern"),TEXT("Western"),TEXT("Central"),TEXT("Metro"),TEXT("Valley"),TEXT("Coastal"),TEXT("Mountain"),TEXT("Red"),TEXT("Blue"),TEXT("Golden"),TEXT("Silver")};
 static const TArray<FString> Suffix={TEXT("Rovers"),TEXT("Wanderers"),TEXT("Town"),TEXT("County"),TEXT("Stars"),TEXT("FC"),TEXT("Athletic"),TEXT("Sport"),TEXT("Legends"),TEXT("Eagles"),TEXT("Lions"),TEXT("Falcons"),TEXT("United"),TEXT("Dynamo"),TEXT("Phoenix")};
 static const TArray<FString> Countries={TEXT("Sweden"),TEXT("England"),TEXT("Spain"),TEXT("Germany"),TEXT("France"),TEXT("Italy"),TEXT("Portugal"),TEXT("Netherlands"),TEXT("Norway"),TEXT("Denmark"),TEXT("Brazil"),TEXT("Argentina"),TEXT("Japan"),TEXT("South Korea"),TEXT("Morocco"),TEXT("Nigeria"),TEXT("United States"),TEXT("Mexico"),TEXT("Australia"),TEXT("Turkey")};
 static const TArray<FString> Positions={TEXT("GK"),TEXT("RB"),TEXT("CB"),TEXT("CB"),TEXT("LB"),TEXT("CDM"),TEXT("CM"),TEXT("CM"),TEXT("CAM"),TEXT("RW"),TEXT("ST"),TEXT("LW"),TEXT("ST"),TEXT("RM"),TEXT("LM"),TEXT("CB"),TEXT("CM"),TEXT("ST"),TEXT("RB"),TEXT("LB"),TEXT("CDM"),TEXT("CAM"),TEXT("RW")};
 FRandomStream R(Seed); TArray<FFootballGeneratedTeam> Teams;
 const int32 Count=FMath::Clamp(TeamCount,1,1000), Size=FMath::Clamp(SquadSize,11,30); Teams.Reserve(Count);
 for(int32 I=0;I<Count;++I) {
  FFootballGeneratedTeam T; T.TeamId=I+1; T.Name=Prefix[R.RandRange(0,Prefix.Num()-1)]+TEXT(" ")+Suffix[R.RandRange(0,Suffix.Num()-1)]+FString::Printf(TEXT(" %03d"),T.TeamId);
  T.Country=Countries[I%Countries.Num()]; T.Rating=R.RandRange(58,91); T.Squad.Reserve(Size);
  for(int32 P=0;P<Size;++P) {
   FFootballGeneratedPlayer X; X.FullName=First[R.RandRange(0,First.Num()-1)]+TEXT(" ")+Last[R.RandRange(0,Last.Num()-1)]; X.ShirtNumber=P+1; X.Position=Positions[P%Positions.Num()];
   const int32 B=FMath::Clamp(T.Rating+R.RandRange(-13,9),40,96); X.Overall=B;
   X.Pace=FMath::Clamp(B+R.RandRange(-12,12),30,99); X.Shooting=FMath::Clamp(B+R.RandRange(-12,12),30,99); X.Passing=FMath::Clamp(B+R.RandRange(-12,12),30,99); X.Dribbling=FMath::Clamp(B+R.RandRange(-12,12),30,99); X.Defending=FMath::Clamp(B+R.RandRange(-12,12),30,99); X.Physical=FMath::Clamp(B+R.RandRange(-12,12),30,99); T.Squad.Add(MoveTemp(X));
  }
  Teams.Add(MoveTemp(T));
 }
 return Teams;
}
FString UFootballWorldDatabase::GetDatabaseDescription(){return TEXT("Procedurally generated fictional football world: 300 clubs by default, 23 players per club, seeded deterministic names and ratings. No real club/player licences are implied.");}