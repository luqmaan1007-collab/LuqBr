Create a Lino game project in the current workspace.

1. Inspect the workspace and existing project.lino before changing files.
2. If no project.lino exists, create one with format lino-project, version 1, engine Lino, a reverse-DNS package.identifier, package.version, and package.entryScene.
3. Create Scenes/Main.luqscene, Scripts, Assets/Imported, Materials, Build, CMakeLists.txt, and a concise GAME_DESIGN.md.
4. Prefer C++20 with CMake for native gameplay code. Use C# with a .csproj when the project targets .NET.
5. Keep all generated paths inside the configured Lino workspace.
6. Build and report actual compiler output. Never claim a successful build unless the build task exits successfully.
