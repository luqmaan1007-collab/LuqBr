using UnrealBuildTool;

public class LuqFootball : ModuleRules
{
    public LuqFootball(ReadOnlyTargetRules Target) : base(Target)
    {
        PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;
        PublicDependencyModuleNames.AddRange(new[] {
            "Core", "CoreUObject", "Engine", "InputCore", "EnhancedInput",
            "UMG", "Slate", "SlateCore", "GameplayTasks", "AIModule",
            "NetCore", "PhysicsCore"
        });
        PrivateDependencyModuleNames.AddRange(new[] { "DeveloperSettings" });
    }
}
