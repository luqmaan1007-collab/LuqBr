import AppKit
import MetalKit
import SwiftUI
import CoreFoundation
import UniformTypeIdentifiers

@MainActor
struct EditorView: View {
    @StateObject private var model = EditorModel()
    @State private var newName = "MyGame"
    @State private var exportFileName = "MyGame"
    @State private var newProjectSheet = false
    @State private var exportSheet = false
    @State private var buildSheet = false
    @State private var mcpSheet = false
    @State private var marketplaceSheet = false
    @State private var showInspector = true
    @State private var showConsole = true
    @State private var tab = "Viewport"
    @State private var sidebar = "Scene"
    @State private var showDashboard = true
    @State private var newFileAlert = false
    @State private var newFilePath = "Scripts/NewFile.txt"
    @State private var dashboardSearch = ""
    @State private var leftPanelWidth: CGFloat = 220
    @State private var inspectorPanelWidth: CGFloat = 245
    @State private var consolePanelHeight: CGFloat = 125
    @State private var leftPanelDragOrigin: CGFloat = 220
    @State private var inspectorPanelDragOrigin: CGFloat = 245
    @State private var consolePanelDragOrigin: CGFloat = 125
    @State private var leftPanelDragging = false
    @State private var inspectorPanelDragging = false
    @State private var consolePanelDragging = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "cube.transparent").font(.title2).foregroundStyle(.cyan)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Lino").font(.headline)
                    Text(model.projectName).font(.system(size: 10)).foregroundStyle(.secondary)
                }
                Divider().frame(height: 26)
                Button { newProjectSheet = true } label: { Label("New", systemImage: "plus") }
                Button { showDashboard = true } label: { Label("Dashboard", systemImage: "square.grid.2x2") }
                Button { model.openProject() } label: { Label("Open / Import Project", systemImage: "folder") }
                Button { model.exportLinoPackage() } label: { Label("Package", systemImage: "archivebox") }
                Button { model.save() } label: { Label("Save", systemImage: "square.and.arrow.down") }
                    .disabled(model.selectedFile == nil)
                Divider().frame(height: 26)
                Button { model.togglePreview() } label: { Label(model.playing ? "Stop Play" : "Play Game", systemImage: model.playing ? "stop.fill" : "play.fill") }.tint(model.playing ? .orange : .green)
                Button { launchStudio() } label: { Label("Studio", systemImage: "cube.transparent") }
                Button { buildSheet = true } label: { Label("Build", systemImage: "hammer") }.disabled(model.busy)
                Button { exportSheet = true } label: { Label("Export", systemImage: "shippingbox") }.tint(.cyan)
                Spacer()
                Button { marketplaceSheet = true } label: { Label("Marketplace", systemImage: "shippingbox") }
                Button { mcpSheet = true } label: { Label("AI Assistant", systemImage: "sparkles") }.tint(.purple)
                Button { showConsole.toggle() } label: { Image(systemName: "terminal") }
                Button { showInspector.toggle() } label: { Image(systemName: "sidebar.right") }
                if model.busy { ProgressView().controlSize(.small) }
            }
            .buttonStyle(.borderless).padding(12).background(.bar)
            Divider()
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    HStack {
                        sidebarButton("Scene")
                        sidebarButton("Files")
                        sidebarButton("Assets")
                    }.padding(7)
                    Divider()
                    if sidebar == "Scene" { scenePanel }
                    else if sidebar == "Files" { filePanel }
                    else { assetPanel }
                }
                .frame(width: leftPanelWidth)
                Rectangle().fill(Color.clear).frame(width: 6).contentShape(Rectangle()).gesture(DragGesture().onChanged { value in
                    if !leftPanelDragging { leftPanelDragOrigin = leftPanelWidth; leftPanelDragging = true }
                    leftPanelWidth = min(420, max(150, leftPanelDragOrigin + value.translation.width))
                }.onEnded { _ in leftPanelDragging = false })
                Divider()
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        tabButton("Viewport")
                        tabButton("Code")
                        tabButton("Game Design")
                        tabButton("Help")
                        Spacer()
                        Text(model.selectedFile ?? "Main Scene").font(.caption2).foregroundStyle(.secondary).padding(.trailing, 12)
                    }.background(.quaternary.opacity(0.35))
                    Divider()
                    if tab == "Viewport" {
                        VStack(spacing: 0) {
                            HStack {
                                Label("SCENE VIEW", systemImage: "view.3d").font(.caption.bold()).foregroundStyle(.secondary)
                                Spacer()
                                Text("LINO • 3D EDITOR").font(.caption2).foregroundStyle(.secondary)
                            }.padding(9)
                            ZStack(alignment: .topLeading) {
                                PlayableSceneViewport(projectURL: model.projectURL, scenePath: model.activeScenePath, playing: false, selectedObject: model.selectedObject, onStopPreview: {}) { name in model.selectedObject = name }
                                if !model.playing {
                                    SceneGizmo { dx, dy in model.moveSelectedBy(dx: dx, dy: dy) }
                                }
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(model.playing ? "PLAY MODE" : "EDITOR MODE")
                                        .font(.system(size: 9, weight: .bold))
                                        .padding(7)
                                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 5))
                                    if model.playing {
                                        Button { model.togglePreview() } label: {
                                            Label("Stop Game", systemImage: "stop.fill")
                                        }
                                        .buttonStyle(.borderedProminent)
                                        .tint(.orange)
                                        .keyboardShortcut(.escape, modifiers: [])
                                    }
                                }
                                .padding(10)
                            }
                            HStack {
                                Label("Perspective", systemImage: "camera").foregroundStyle(.secondary)
                                Spacer()
                                Text(model.playing ? "WASD / Arrow Keys to Move • Space to Jump" : "Scene editor • Select and transform objects").foregroundStyle(.secondary)
                            }.font(.caption2).padding(8).background(.quaternary.opacity(0.35))
                        }
                    } else if tab == "Code" {
                        VStack(spacing: 0) {
                            HStack {
                                Text(model.selectedFile ?? "Select a file").font(.caption)
                                Spacer()
                                Button("Save") { model.save() }.disabled(model.selectedFile == nil)
                            }.padding(8)
                            Divider()
                            TextEditor(text: $model.editorText).font(.system(size: 12, design: .monospaced))
                                .scrollContentBackground(.hidden).padding(6)
                        }
                    } else if tab == "Game Design" {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("GAME DESIGN").font(.headline)
                            Text("Describe the core loop, player abilities, levels, enemies, progression, UI, audio and platforms. Your MCP-connected AI can turn this brief into game systems.")
                                .font(.caption).foregroundStyle(.secondary)
                            TextEditor(text: $model.gameBrief).font(.system(size: 12))
                            Button("Save game design") { model.saveBrief() }.buttonStyle(.borderedProminent)
                            Spacer()
                        } .padding(14)
                    } else {
                        ScrollView { VStack(alignment: .leading, spacing: 12) { Text("Lino Editor Help").font(.title.bold()); Text("Create a project with New. Every project contains project.lino, the package manifest and identifier. Open a project folder or import a ZIP. Use Scene to add cameras, lights, characters and procedural 3D primitives. Drag the viewport gizmo or edit Position, Rotation and Scale in Inspector. Use Files to edit C++ (.cpp/.h/.hpp) and C# (.cs/.csproj) source. Build compiles CMake C++ or .NET projects. Export creates platform packages when the required platform toolchain and signing credentials are installed. Use AI / MCP to connect Claude or ChatGPT to the engine workspace."); Text("Supported source languages").font(.headline); Text("C++20 through CMake and C# through the .NET SDK are native Lino gameplay options. Lua/Luau is for Roblox projects only; use the Roblox project template with Rojo and Roblox Studio. Java and Kotlin files can be created and edited, but need their own project and toolchain and are not native Lino gameplay runtimes."); Text("3D model creation").font(.headline); Text("Scene → Create 3D Model adds editable built-in primitives. Import glTF/GLB assets into Assets/Imported; complete glTF material/animation conversion remains in development."); Text("Export requirements").font(.headline); Text("DMG requires macOS. EXE requires Windows or a configured MinGW cross toolchain. APK requires Android SDK/NDK and a Gradle Android project. IPA requires Xcode signing and provisioning."); }.frame(maxWidth: .infinity, alignment: .leading).padding(20) }
                    }
                }
                if showInspector {
                    Rectangle().fill(Color.clear).frame(width: 6).contentShape(Rectangle()).gesture(DragGesture().onChanged { value in
                        if !inspectorPanelDragging { inspectorPanelDragOrigin = inspectorPanelWidth; inspectorPanelDragging = true }
                        inspectorPanelWidth = min(420, max(190, inspectorPanelDragOrigin - value.translation.width))
                    }.onEnded { _ in inspectorPanelDragging = false })
                    Divider()
                    VStack(alignment: .leading, spacing: 12) {
                        Text("INSPECTOR").font(.caption.bold()).foregroundStyle(.secondary)
                        TextField("Object name", text: $model.selectedObject).font(.headline)
                        Divider()
                        Text("TRANSFORM").font(.caption.bold()).foregroundStyle(.secondary)
                        ForEach(["Position","Rotation","Scale"], id: \.self) { item in
                            VStack(alignment: .leading, spacing: 5) {
                                Text(item).font(.caption).foregroundStyle(.secondary)
                                HStack {
                                    ForEach(["X","Y","Z"], id: \.self) { axis in
                                        TextField(axis, text: Binding(get: { model.transformValue(item, axis: axis) }, set: { model.setTransformValue(item, axis: axis, value: $0) }))
                                            .textFieldStyle(.roundedBorder).frame(maxWidth: .infinity)
                                    }
                                }
                            }
                        }
                        Divider()
                        Text("PBR MATERIAL").font(.caption.bold()).foregroundStyle(.secondary)
                        HStack { Text("Metallic"); Spacer(); Text(model.metallic.formatted(.number.precision(.fractionLength(2)))).foregroundStyle(.secondary) }
                        Slider(value: $model.metallic, in: 0...1)
                        HStack { Text("Roughness"); Spacer(); Text(model.roughness.formatted(.number.precision(.fractionLength(2)))).foregroundStyle(.secondary) }
                        Slider(value: $model.roughness, in: 0...1)
                        Toggle("Cast shadows", isOn: .constant(true))
                        Toggle("Receive shadows", isOn: .constant(true))
                        Spacer()
                        Text("Transforms and PBR material values are saved. Custom properties and component data are preserved when scenes are edited.")
                            .font(.caption2).foregroundStyle(.secondary)
                    }.padding(12).frame(width: inspectorPanelWidth)
                }
            }
            Divider()
            if showConsole {
                VStack(spacing: 0) {
                    Rectangle().fill(Color.clear).frame(height: 6).contentShape(Rectangle()).gesture(DragGesture().onChanged { value in
                        if !consolePanelDragging { consolePanelDragOrigin = consolePanelHeight; consolePanelDragging = true }
                        consolePanelHeight = min(420, max(70, consolePanelDragOrigin - value.translation.height))
                    }.onEnded { _ in consolePanelDragging = false })
                    HStack {
                        Text("OUTPUT").font(.caption.bold()).foregroundStyle(.secondary)
                        Spacer()
                        Button { model.output = "Output cleared." } label: { Image(systemName: "trash") }.buttonStyle(.plain)
                        Button { showConsole = false } label: { Image(systemName: "xmark") }.buttonStyle(.plain)
                    }.padding(7)
                    Divider()
                    ScrollView {
                        Text(model.output).font(.system(size: 10, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled).padding(8)
                    }.frame(height: consolePanelHeight)
                }.background(.quaternary.opacity(0.2))
            }
            HStack {
                Circle().fill(model.busy ? .orange : .green).frame(width: 6, height: 6)
                Text(model.status).font(.caption2)
                Spacer()
                Text(model.projectURL.path).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }.padding(.horizontal, 10).padding(.vertical, 5).background(.bar)
        }
        .frame(minWidth: 900, minHeight: 600)
        .preferredColorScheme(.light)
        .alert("Create game project", isPresented: $newProjectSheet) {
            TextField("Project name", text: $newName)
            Button("Create") { model.createProject(named: newName) }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Choose a destination folder for your new game.") }
        .sheet(isPresented: $exportSheet) { exportPanel }
        .sheet(isPresented: $buildSheet) { buildPanel }
        .sheet(isPresented: $mcpSheet) { AIHubView(projectURL: model.projectURL, mcpExecutableURL: model.engineRoot.appendingPathComponent("bin/luqengine-mcp")) }
        .sheet(isPresented: $marketplaceSheet) { MarketplaceView(projectURL: model.projectURL) }
        .onOpenURL { if model.openProject(at: $0) { showDashboard = false } }
        .alert("Create project file", isPresented: $newFileAlert) {
            TextField("Relative path", text: $newFilePath)
            Button("Create") { model.createFile(at: newFilePath) }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Example: Scripts/Enemy.cpp or Data/levels.json") }
        .overlay { if showDashboard { dashboardPanel.transition(.opacity) } }
        .onChange(of: model.requestedPanel) { panel in
            switch panel {
            case "dashboard": showDashboard = true
            case "marketplace": marketplaceSheet = true
            case "ai": mcpSheet = true
            case "build": buildSheet = true
            case "export": exportSheet = true
            case "console": showConsole = true
            case "inspector": showInspector = true
            default: break
            }
            model.requestedPanel = ""
        }
        .onChange(of: model.requestedTab) { value in
            if !value.isEmpty { tab = value; model.requestedTab = "" }
        }
    }


    private var dashboardPanel: some View {
        ZStack {
            Color(red: 0.91, green: 0.92, blue: 0.93).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 26) {
                HStack(spacing: 14) {
                    Image(systemName: "cube.transparent").font(.system(size: 42, weight: .light)).foregroundStyle(.cyan)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Lino").font(.system(size: 34, weight: .bold, design: .rounded))
                        Text("GAME DEVELOPMENT STUDIO").font(.caption2.weight(.semibold)).tracking(2).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Spacer()
                    HStack(spacing: 7) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField("Search projects", text: $dashboardSearch)
                            .textFieldStyle(.plain)
                            .frame(width: 190)
                        if !dashboardSearch.isEmpty {
                            Button { dashboardSearch = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 11).padding(.vertical, 8)
                    .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 9))
                    Text("PROJECT HUB").font(.caption.bold()).tracking(1.5).foregroundStyle(.secondary)
                }
                HStack(spacing: 14) {
                    dashboardAction("Create Project", subtitle: "Start a new .lino game", icon: "plus.square.fill", tint: .cyan) {
                        showDashboard = false
                        newProjectSheet = true
                    }
                    dashboardAction("Open Project", subtitle: "Open a folder or project.lino", icon: "folder.fill", tint: .blue) {
                        if model.openProject() { showDashboard = false }
                    }
                    dashboardAction("Import ZIP", subtitle: "Import a Lino project archive", icon: "archivebox.fill", tint: .purple) {
                        if model.openProject() { showDashboard = false }
                    }
                    dashboardAction("Roblox Luau", subtitle: "Create a Roblox + Rojo project", icon: "gamecontroller.fill", tint: .orange) {
                        showDashboard = false
                        model.createRobloxProject(named: newName)
                    }
                }
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("YOUR PROJECTS").font(.caption.bold()).tracking(1.2).foregroundStyle(.secondary)
                        Spacer()
                        Text("\(model.recentProjectPaths.filter { dashboardSearch.isEmpty || URL(fileURLWithPath: $0).lastPathComponent.localizedCaseInsensitiveContains(dashboardSearch) || $0.localizedCaseInsensitiveContains(dashboardSearch) }.count) found").font(.caption2).foregroundStyle(.tertiary)
                    }
                    if model.recentProjectPaths.isEmpty {
                        Text("Your created and opened projects will appear here.").font(.caption).foregroundStyle(.secondary)
                            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                            .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
                    } else {
                        ScrollView {
                            VStack(spacing: 7) {
                                ForEach(model.recentProjectPaths.filter { dashboardSearch.isEmpty || URL(fileURLWithPath: $0).lastPathComponent.localizedCaseInsensitiveContains(dashboardSearch) || $0.localizedCaseInsensitiveContains(dashboardSearch) }, id: \.self) { path in
                                    HStack(spacing: 10) {
                                        Image(systemName: "folder.fill").foregroundStyle(.cyan)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(URL(fileURLWithPath: path).lastPathComponent).font(.subheadline.weight(.semibold))
                                            Text(path).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                        }
                                        Spacer()
                                        Text("Double-click to open").font(.caption2).foregroundStyle(.tertiary)
                                        Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.tertiary)
                                    }
                                    .padding(11).frame(maxWidth: .infinity, alignment: .leading)
                                    .background(.quaternary.opacity(0.28), in: RoundedRectangle(cornerRadius: 9))
                                    .contentShape(RoundedRectangle(cornerRadius: 9))
                                    .onTapGesture(count: 2) {
                                        if model.openRecentProject(path) { showDashboard = false }
                                    }
                                    .accessibilityAddTraits(.isButton)
                                }
                            }
                            if model.recentProjectPaths.contains(where: { dashboardSearch.isEmpty || URL(fileURLWithPath: $0).lastPathComponent.localizedCaseInsensitiveContains(dashboardSearch) || $0.localizedCaseInsensitiveContains(dashboardSearch) }) == false {
                                Text("No projects match your search.").font(.caption).foregroundStyle(.secondary).padding(14)
                            }
                        }.frame(maxHeight: 180)
                    }
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text("GET STARTED").font(.caption.bold()).tracking(1.2).foregroundStyle(.secondary)
                    HStack(spacing: 12) {
                        dashboardInfo("Project Explorer", "Browse folders, create files and edit source.", "folder")
                        dashboardInfo("Game Preview", "Run the scene and control the player.", "gamecontroller")
                        dashboardInfo("AI Assistant", "Connect ChatGPT or Claude using MCP.", "sparkles")
                    }
                }
                Spacer()
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Continue with starter project").font(.headline)
                        Text(model.projectName + " • " + model.projectURL.path).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    Button("Open Editor") { showDashboard = false }.buttonStyle(.borderedProminent).controlSize(.large)
                }
                .padding(18).background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 14))
            }
            .padding(34).frame(maxWidth: 1050, maxHeight: .infinity, alignment: .topLeading)
        }
        .zIndex(20)
    }

    private func dashboardAction(_ title: String, subtitle: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: icon).font(.system(size: 28)).foregroundStyle(tint)
                Text(title).font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 128, alignment: .leading)
            .padding(18).background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(tint.opacity(0.25), lineWidth: 1))
        }.buttonStyle(.plain)
    }

    private func dashboardInfo(_ title: String, _ detail: String, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon).font(.subheadline.weight(.semibold))
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
            .padding(12).background(.quaternary.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
    }

    private func sidebarButton(_ title: String) -> some View {
        Button(title) { sidebar = title }
            .font(.caption).frame(maxWidth: .infinity).padding(7)
            .background(sidebar == title ? Color.accentColor.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 6))
            .buttonStyle(.plain)
    }

    private func tabButton(_ title: String) -> some View {
        Button(title) { tab = title }.font(.caption)
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(tab == title ? Color.accentColor.opacity(0.16) : .clear)
            .buttonStyle(.plain)
    }

    private var scenePanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("SCENES").font(.caption.bold()).foregroundStyle(.secondary)
                Spacer()
                Menu {
                    Button("Cube") { model.addObject("mesh", mesh: "cube") }
                    Button("Sphere") { model.addObject("mesh", mesh: "sphere") }
                    Button("Cylinder") { model.addObject("mesh", mesh: "cylinder") }
                    Button("Cone") { model.addObject("mesh", mesh: "cone") }
                    Button("Torus") { model.addObject("mesh", mesh: "torus") }
                    Button("Capsule") { model.addObject("mesh", mesh: "capsule") }
                    Button("Camera") { model.addObject("camera") }
                    Button("Light") { model.addObject("directional_light") }
                    Button("Character") { model.addObject("character") }
                    Button("Physics Body") { model.addObject("rigid_body") }
                } label: { Image(systemName: "plus.circle") }
            }.padding(.horizontal, 10).padding(.top, 12)
            ScrollView(.horizontal, showsIndicators: true) {
                HStack(spacing: 9) {
                    ForEach(model.sceneFiles, id: \.self) { path in
                        let active = model.activeScenePath == path
                        Button { model.openScene(path) } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 7).fill(active ? Color.accentColor.opacity(0.24) : Color.secondary.opacity(0.12))
                                    Image(systemName: "cube.transparent").font(.system(size: 19, weight: .medium)).foregroundStyle(active ? Color.accentColor : Color.secondary)
                                }.frame(height: 38)
                                Text(URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent)
                                    .font(.system(size: 10, weight: active ? .bold : .medium))
                                    .lineLimit(1)
                                Text(active ? "ACTIVE SCENE" : "OPEN SCENE")
                                    .font(.system(size: 8, weight: .semibold)).foregroundStyle(.secondary)
                            }
                            .frame(width: 112, height: 72)
                            .padding(6)
                            .background(active ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.07), in: RoundedRectangle(cornerRadius: 9))
                            .overlay(RoundedRectangle(cornerRadius: 9).stroke(active ? Color.accentColor.opacity(0.65) : Color.secondary.opacity(0.18), lineWidth: 1))
                        }.buttonStyle(.plain)
                    }
                }.padding(.horizontal, 8)
            }.frame(height: 88)
            HStack { Text("HIERARCHY").font(.caption.bold()).foregroundStyle(.secondary); Spacer(); Text(model.activeScenePath).font(.system(size: 9)).foregroundStyle(.tertiary).lineLimit(1) }.padding(.horizontal, 10)
            ScrollView {
                VStack(spacing: 2) {
            ForEach(model.sceneObjects, id: \.self) { name in
                Button {
                    model.selectedObject = name
                    tab = "Viewport"
                } label: {
                    Label(name, systemImage: name == "Player" ? "figure.run" : name == "Sun" ? "sun.max" : name == "Main Camera" ? "camera" : "cube")
                        .font(.system(size: 11)).frame(maxWidth: .infinity, alignment: .leading)
                        .padding(6).background(model.selectedObject == name ? Color.accentColor.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: 5))
                }.buttonStyle(.plain)
            }
                }
            }.frame(maxHeight: .infinity)
            Divider().padding(.vertical, 4)
            Button { model.createScene() } label: { Label("New Scene", systemImage: "plus.rectangle") }
            Button { model.importAssets() } label: { Label("Import Assets…", systemImage: "square.and.arrow.down") }
            Menu {
                Button("Cube") { model.addObject("mesh", mesh: "cube") }
                Button("Sphere") { model.addObject("mesh", mesh: "sphere") }
                Button("Cylinder") { model.addObject("mesh", mesh: "cylinder") }
                Button("Cone") { model.addObject("mesh", mesh: "cone") }
                Button("Torus") { model.addObject("mesh", mesh: "torus") }
                Button("Capsule") { model.addObject("mesh", mesh: "capsule") }
            } label: { Label("Create 3D Model", systemImage: "cube.transparent") }
            Spacer()
        }.padding(10)
    }

    private var filePanel: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("PROJECT FILES").font(.caption.bold()).foregroundStyle(.secondary)
                Spacer()
                Menu {
                    Button("New C++ Source") { model.createScript(language: "cpp") }
                    Button("New C# Source") { model.createScript(language: "cs") }
                    Button("New Lua / Luau Script (Roblox)") { model.createScript(language: "lua") }
                    Button("New Java Source") { model.createScript(language: "java") }
                    Button("New Kotlin Source") { model.createScript(language: "kt") }
                    Button("New File…") { newFilePath = "Scripts/NewFile.txt"; newFileAlert = true }
                    Button("New Folder…") { model.createFolder() }
                } label: { Image(systemName: "doc.badge.plus") }.buttonStyle(.plain)
            }
            ScrollView {
                ForEach(model.files, id: \.self) { path in
                    Button { model.openFile(path); tab = "Code" } label: {
                        Label(URL(fileURLWithPath: path).lastPathComponent, systemImage: icon(for: path)).font(.system(size: 10))
                            .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.leading, CGFloat(max(0, path.split(separator: "/").count - 1) * 13))
                            .padding(.vertical, 5).padding(.trailing, 5)
                            .background(model.selectedFile == path ? Color.accentColor.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: 4))
                    }.buttonStyle(.plain)
                }
            }
            Button { model.refreshFiles() } label: { Label("Refresh", systemImage: "arrow.clockwise") }
        }.padding(10)
    }

    private var assetPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button("Validate Project") { model.validateProject() }.buttonStyle(.bordered)
                Button("Asset Audit") { model.auditAssets() }.buttonStyle(.bordered)
            }
            Text("Asset size, duplicate names and missing scene references are checked without modifying files.")
                .font(.caption2).foregroundStyle(.secondary)
            HStack {
                Text("ASSET LIBRARY").font(.caption.bold()).foregroundStyle(.secondary)
                Spacer()
                Button { model.importAssets() } label: { Image(systemName: "plus") }.buttonStyle(.plain)
            }
            ForEach(model.files.filter { $0.hasPrefix("Assets/") }, id: \.self) { path in
                Label(URL(fileURLWithPath: path).lastPathComponent, systemImage: icon(for: path)).font(.system(size: 10))
            }
            Spacer()
            Button("Import Models / Textures") { model.importAssets() }.buttonStyle(.bordered)
        }.padding(10)
    }

    private func icon(for path: String) -> String {
        switch URL(fileURLWithPath: path).pathExtension.lowercased() {
        case "luqscene": return "square.3.layers.3d"
        case "swift","cpp","h","hpp","cs","csproj","gd","lua": return "chevron.left.forwardslash.chevron.right"
        case "glb","gltf","obj","fbx": return "cube"
        case "png","jpg","jpeg","webp": return "photo"
        case "wav","ogg","mp3": return "waveform"
        default: return "doc.text"
        }
    }

    private func launchStudio() {
        let executable = Bundle.main.bundleURL
            .appendingPathComponent("Contents/Resources/Engine/bin/LinoStudio")
        guard FileManager.default.isExecutableFile(atPath: executable.path) else {
            let alert = NSAlert()
            alert.messageText = "Lino Studio component is missing"
            alert.informativeText = "Rebuild or reinstall Lino to restore its bundled Studio component."
            alert.runModal()
            return
        }
        let process = Process()
        process.executableURL = executable
        process.arguments = [model.projectURL.path]
        process.currentDirectoryURL = model.projectURL
        do {
            try process.run()
            model.log("Launched bundled Lino Studio.")
        } catch {
            let alert = NSAlert()
            alert.messageText = "Could not launch Lino Studio"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    private var buildPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Build Game", systemImage: "hammer.fill").font(.title2.bold())
            Text("Choose the platform you want to build for. Lino checks the required tools and reports missing dependencies.")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Button("Scan installed packages") { model.scanBuildDependencies() }
                Spacer()
                Text("Found tools are reused; missing tools are reported before build.").font(.caption2).foregroundStyle(.secondary)
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(EngineBuildTarget.allCases) { target in
                    Button {
                        model.buildTarget = target
                    } label: {
                        VStack(alignment: .leading, spacing: 7) {
                            Image(systemName: target.icon).font(.title2)
                            Text(target.title).font(.headline)
                            Text(target.subtitle).font(.caption2).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
                        .padding(12)
                        .background(model.buildTarget == target ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 9))
                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(model.buildTarget == target ? Color.accentColor : Color.clear, lineWidth: 1.5))
                    }.buttonStyle(.plain)
                }
            }
            HStack {
                Button("Cancel") { buildSheet = false }
                Spacer()
                Button("Build for " + model.buildTarget.title) {
                    buildSheet = false
                    model.build(for: model.buildTarget)
                }.buttonStyle(.borderedProminent).disabled(model.busy)
            }
        }.padding(20).frame(width: 470)
    }

    private var exportPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Build & Export", systemImage: "shippingbox.fill").font(.title2.bold())
            Text("Choose a platform and output folder. Export tasks run in the background and report progress in Output.")
                .font(.caption).foregroundStyle(.secondary)
            Picker("Platform", selection: $model.exportTarget) {
                ForEach(EngineExport.allCases.filter { $0 != .dmg }) { item in Text(item.title).tag(item) }
            }
            Text(model.exportTarget.description).font(.caption).foregroundStyle(.secondary)
            TextField("Output filename", text: $exportFileName)
                .textFieldStyle(.roundedBorder)
            Text("The exported game opens as its own app, not as Lino Studio.").font(.caption2).foregroundStyle(.secondary)
            if model.exportTarget == .ipa {
                TextField("Apple Developer Team ID", text: $model.ipaTeamID)
                TextField("Apple Distribution signing identity", text: $model.ipaSigningIdentity)
                HStack {
                    Button("Choose ExportOptions.plist") { model.chooseExportOptions() }
                    Text(model.ipaExportOptionsURL?.lastPathComponent ?? "No export profile selected").font(.caption).foregroundStyle(.secondary)
                }
                Text("Apple ID authentication and certificates are managed securely by Xcode. Lino does not store your Apple ID password.").font(.caption2).foregroundStyle(.secondary)
            }
            HStack {
                Button("Cancel") { exportSheet = false }
                Spacer()
                Button("Choose Output & Export") {
                    exportSheet = false
                    model.chooseExportFolder(fileName: exportFileName)
                }.buttonStyle(.borderedProminent).disabled(model.busy)
            }
        }.padding(20).frame(width: 470)
    }

    private var mcpPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Label("Connect an AI assistant", systemImage: "sparkles").font(.title2.bold())
                Text("The files created here are installable MCP integrations. The Claude .mcpb file is a Claude Desktop extension bundle; do not paste it into a chat or try to run it as a normal app.")
                    .font(.callout).foregroundStyle(.secondary)
                GroupBox("1. Claude Desktop — install the .mcpb extension") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("The .mcpb suffix is the correct extension-bundle file type. Keep the extension unchanged. Do not unzip it, rename it to .zip, double-click it in Finder, or paste it into a chat.")
                            .font(.callout).foregroundStyle(.secondary)
                        Label("In Lino, choose Claude Desktop in this panel and generate the connection package. Find Lino-Claude-Desktop.mcpb in the Lino AI Connections folder (usually ~/Downloads/Lino AI Connections).", systemImage: "1.circle")
                        Label("Open Claude Desktop and go to Claude → Settings → Extensions.", systemImage: "2.circle")
                        Label("Open Advanced and choose Install Extension. If the install action is shown directly on the Extensions page, use that.", systemImage: "3.circle")
                        Label("In the file picker, select Lino-Claude-Desktop.mcpb from the Lino AI Connections folder and confirm installation.", systemImage: "4.circle")
                        Label("Review and approve Claude's install/enable prompt. If asked for a workspace, choose the Lino project folder that directly contains project.lino.", systemImage: "5.circle")
                        Label("Enable Lino under Settings → Extensions, start a new Claude chat, and check the tools menu for Lino tools.", systemImage: "6.circle")
                        Text("If macOS asks which app should open .mcpb, cancel. Install it from inside Claude Desktop. If Install Extension is missing, update Claude Desktop; some builds may not expose local extension installation.")
                            .font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                GroupBox("2. ChatGPT Desktop / Codex — use the MCP ZIP") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("The ZIP is not a Claude extension. Extract it to a permanent folder first.")
                        Label("Open the extracted folder and read its README.", systemImage: "1.circle")
                        Label("For Codex, merge the supplied config.toml entries into ~/.codex/config.toml. Keep your other settings.", systemImage: "2.circle")
                        Label("For a desktop client that supports local MCP servers, add the supplied server configuration and point it to the included Lino MCP executable.", systemImage: "3.circle")
                        Label("Restart or reload the MCP connection and verify that Lino tools appear.", systemImage: "4.circle")
                        Text("ChatGPT web cannot access an MCP executable or configuration file stored only on your Mac.")
                            .font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                GroupBox("3. Keep Lino connected") {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Keep Lino Studio open with the same project loaded. The project root must contain project.lino. The integration is scoped to the selected project folder.")
                        Text("For live viewport editing, also keep the native Lino Studio editor open on that same project. File and project tools are separate from live editor controls.")
                        Text("Ask your assistant to inspect the project first, for example: “Inspect the open Lino project and summarize its scenes and build setup.”")
                    }.font(.caption).frame(maxWidth: .infinity, alignment: .leading)
                }
                GroupBox("4. What the tools can do") {
                    Text("Inspect projects and files, create and edit scenes, add and transform objects, write scripts, update the game design brief, run supported builds, launch a built game, and control supported editor panels. Live Studio tools can inspect the in-memory scene and edit supported mesh and transform data while the native Studio session is connected.")
                        .font(.caption).frame(maxWidth: .infinity, alignment: .leading)
                }
                GroupBox("Troubleshooting") {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("• No tools appear: restart the assistant app and reload its MCP connection.")
                        Text("• Extension cannot find the project: choose the folder that directly contains project.lino.")
                        Text("• Live tools report disconnected: open Lino Studio on the same project and keep it running.")
                        Text("• MCP executable missing: rebuild Lino's MCP server, then regenerate the connection package from the AI Assistant panel.")
                        Text("• Permission or path error: the server intentionally cannot access files outside its configured workspace.")
                    }.font(.caption).frame(maxWidth: .infinity, alignment: .leading)
                }
                Text("Current workspace").font(.caption.bold())
                Text(model.projectURL.path).font(.system(size: 10, design: .monospaced)).textSelection(.enabled)
                Text("Local MCP configuration (for clients that request JSON)").font(.caption.bold())
                Text(model.mcpConfig()).font(.system(size: 10, design: .monospaced))
                    .textSelection(.enabled).padding(10).background(.quaternary, in: RoundedRectangle(cornerRadius: 7))
                HStack {
                    Button("Copy MCP Config") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(model.mcpConfig(), forType: .string)
                        model.log("Copied MCP configuration.")
                    }.buttonStyle(.borderedProminent)
                    Button("Open Full Setup Guide") {
                        NSWorkspace.shared.open(model.engineRoot.appendingPathComponent("Integrations/AI_ASSISTANT.md"))
                    }
                    Spacer()
                    Button("Done") { mcpSheet = false }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: 650, height: 680)
    }
}

private struct SceneGizmo: View {
    let onMove: (Double, Double) -> Void
    @State private var lastX: CGFloat = 0
    @State private var lastY: CGFloat = 0

    var body: some View {
        ZStack {
            Capsule().fill(.red).frame(width: 92, height: 5)
                .overlay(Circle().fill(.red).frame(width: 18, height: 18).offset(x: 46))
                .offset(x: 46)
                .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                    let delta = value.translation.width - lastX
                    lastX = value.translation.width
                    onMove(Double(delta) / 100.0, 0)
                }.onEnded { _ in lastX = 0 })
            Capsule().fill(.green).frame(width: 5, height: 92)
                .overlay(Circle().fill(.green).frame(width: 18, height: 18).offset(y: -46))
                .offset(y: -46)
                .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                    let delta = value.translation.height - lastY
                    lastY = value.translation.height
                    onMove(0, -Double(delta) / 100.0)
                }.onEnded { _ in lastY = 0 })
        }
        .frame(width: 150, height: 150)
        .position(x: 170, y: 170)
        .accessibilityLabel("Move selected object")
    }
}

enum EngineBuildTarget: String, CaseIterable, Identifiable {
    case macOS, windows, android, iPhone
    var id: String { rawValue }
    var title: String {
        switch self {
        case .macOS: return "macOS"
        case .windows: return "Windows"
        case .android: return "Android"
        case .iPhone: return "iPhone (iOS)"
        }
    }
    var subtitle: String {
        switch self {
        case .macOS: return "Build a Mac game"
        case .windows: return "Export a Windows .exe"
        case .android: return "Export an Android .apk"
        case .iPhone: return "Archive an iOS .ipa"
        }
    }
    var icon: String {
        switch self {
        case .macOS: return "laptopcomputer"
        case .windows: return "desktopcomputer"
        case .android: return "smartphone"
        case .iPhone: return "iphone"
        }
    }
}

enum EngineExport: String, CaseIterable, Identifiable {
    case macosGame, roblox, dmg, apk, ipa, exe
    var id: String { rawValue }
    var title: String {
        switch self {
        case .macosGame: return "Mac Game"
        case .roblox: return "Roblox Place (.rbxl)"
        case .dmg: return "Lino Editor DMG"
        case .apk: return "Android APK"
        case .ipa: return "iOS IPA"
        case .exe: return "Windows EXE"
        }
    }
    var description: String {
        switch self {
        case .macosGame: return "Build the current CMake game and package its game executable as a standalone macOS app. This does not package the Lino editor."
        case .roblox: return "Build a real binary Roblox place (.rbxl) from default.project.json using Rojo. This is not an XML .rbxlx file."
        case .dmg: return "Package the Lino editor application."
        case .apk: return "Build a Gradle Android project with its Android application target."
        case .ipa: return "Archive an Xcode iOS project. Apple signing and provisioning are required."
        case .exe: return "Build a CMake project using a Windows-capable toolchain."
        }
    }
}

@MainActor
final class EditorModel: ObservableObject {
    @Published var projectURL: URL
    @Published var projectName = "StarterGame"
    @Published var files: [String] = []
    @Published var selectedFile: String?
    @Published var editorText = ""
    @Published var gameBrief = ""
    @Published var output = "Lino ready. Create or open a project."
    @Published var status = "Ready"
    @Published var busy = false
    @Published var playing = false
    @Published var selectedObject = "Player" { didSet { loadSelectedTransform() } }
    @Published var transformPosition = [0.0, 1.0, 0.0]
    @Published var transformRotation = [0.0, 0.0, 0.0]
    @Published var transformScale = [1.0, 1.0, 1.0]
    @Published var sceneObjects = ["Main Camera","Sun","Ground","Player","First Objective"]
    @Published var sceneFiles: [String] = ["Scenes/Main.luqscene"]
    @Published var activeScenePath = "Scenes/Main.luqscene"
    @Published var metallic = 0.15 { didSet { if !loadingObjectProperties { persistSelectedMaterial() } } }
    @Published var roughness = 0.42 { didSet { if !loadingObjectProperties { persistSelectedMaterial() } } }
    private var loadingObjectProperties = false
    private var playtestProcess: Process?
    @Published var exportTarget: EngineExport = .macosGame
    @Published var buildTarget: EngineBuildTarget = .macOS
    @Published var ipaTeamID = ""
    @Published var ipaSigningIdentity = "Apple Distribution"
    @Published var ipaExportOptionsURL: URL?
    @Published var recentProjectPaths: [String] = []
    @Published var requestedPanel = ""
    @Published var requestedTab = ""

    private let fm = FileManager.default
    private let recentProjectsKey = "Lino.RecentProjects"
    private var appBridgeTimer: Timer?
    private var appBridgeRoots: [URL] = []

    init() {
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Lino/Projects/StarterGame", isDirectory: true)
        projectURL = base
        appBridgeRoots = [base]
        recentProjectPaths = (UserDefaults.standard.stringArray(forKey: recentProjectsKey) ?? []).filter { FileManager.default.fileExists(atPath: URL(fileURLWithPath: $0).appendingPathComponent("project.lino").path) }
        do {
            try makeStarter(at: base, name: "StarterGame")
            rememberProject(base)
            refreshFiles()
            refreshSceneFiles()
            refreshSceneObjects()
            openFile("Scenes/Main.luqscene")
        } catch { log(error.localizedDescription) }
        publishAppBridgeStatus()
        appBridgeTimer = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.processAppBridgeRequest() }
        }
        log("Lino editor session started")
    }

    deinit {
        appBridgeTimer?.invalidate()
    }

    private func publishAppBridgeStatus() {
        let marker: [String: Any] = ["protocol":"lino-app-control","version":1,"project":projectURL.path,"pid":ProcessInfo.processInfo.processIdentifier]
        guard let data = try? JSONSerialization.data(withJSONObject:marker,options:[.sortedKeys]) else { return }
        let roots = Array(Set(appBridgeRoots + [projectURL]))
        for folder in roots { try? data.write(to:folder.appendingPathComponent(".lino-app.json"),options:.atomic) }
    }

    private func processAppBridgeRequest() {
        let roots = Array(Set(appBridgeRoots + [projectURL]))
        guard let bridgeRoot = roots.first(where: { fm.fileExists(atPath:$0.appendingPathComponent(".lino-app-request.json").path) }) else { return }
        let requestURL = bridgeRoot.appendingPathComponent(".lino-app-request.json")
        guard let data = try? Data(contentsOf:requestURL),
              let request = try? JSONSerialization.jsonObject(with:data) as? [String:Any],
              let requestID = request["requestId"] as? String,
              let action = request["action"] as? String else { return }
        try? fm.removeItem(at:requestURL)
        var response: [String:Any] = ["requestId":requestID,"ok":true]
        do {
            switch action {
            case "inspect":
                refreshFiles()
                refreshSceneObjects()
                response["project"] = projectURL.path
                response["projectName"] = projectName
                response["selectedFile"] = selectedFile ?? ""
                response["selectedObject"] = selectedObject
                response["playing"] = playing
                response["busy"] = busy
                response["files"] = files
                response["sceneObjects"] = sceneObjects
                response["sceneFiles"] = sceneFiles
                response["activeScene"] = activeScenePath
                response["status"] = status
            case "refresh":
                refreshFiles()
                refreshSceneObjects()
                response["files"] = files
                response["sceneObjects"] = sceneObjects
            case "create_project":
                let name = safeProjectName(request["name"] as? String ?? "NewGame")
                let folder = projectURL.appendingPathComponent(name,isDirectory:true)
                try makeStarter(at:folder,name:name)
                try openProjectFolder(folder)
                response["project"] = folder.path
            case "open_project":
                let path = request["path"] as? String ?? ""
                let folder = try appBridgeResolve(path)
                try openProjectFolder(folder)
                response["project"] = projectURL.path
            case "save":
                save()
                response["saved"] = selectedFile ?? ""
            case "create_scene":
                createScene()
                response["created"] = "scene"
            case "create_script":
                let language = request["language"] as? String ?? "cpp"
                createScript(language:language)
                response["created"] = language
            case "package_project":
                exportLinoPackage()
                response["accepted"] = true
            case "set_game_brief":
                gameBrief = request["content"] as? String ?? ""
                saveBrief()
                response["saved"] = "GAME_DESIGN.md"
            case "open_dashboard":
                requestedPanel = "dashboard"
            case "open_marketplace":
                requestedPanel = "marketplace"
            case "open_ai_assistant":
                requestedPanel = "ai"
            case "open_build":
                requestedPanel = "build"
            case "open_export":
                requestedPanel = "export"
            case "show_console":
                requestedPanel = "console"
            case "show_inspector":
                requestedPanel = "inspector"
            case "set_tab":
                let value = request["tab"] as? String ?? "Viewport"
                guard ["Viewport","Code","Game Design","Help"].contains(value) else { throw NSError(domain:"LinoAppBridge",code:10,userInfo:[NSLocalizedDescriptionKey:"Unknown editor tab."]) }
                requestedTab = value
            case "open_file":
                let path = request["path"] as? String ?? ""
                openFile(path)
                response["selectedFile"] = selectedFile ?? ""
            case "create_file":
                let path = request["path"] as? String ?? ""
                let url = try appBridgeResolve(path, missing:true)
                guard !fm.fileExists(atPath:url.path) else { throw NSError(domain:"LinoAppBridge",code:1,userInfo:[NSLocalizedDescriptionKey:"File already exists."]) }
                let content = request["content"] as? String ?? ""
                guard content.utf8.count <= 2_000_000 else { throw NSError(domain:"LinoAppBridge",code:13,userInfo:[NSLocalizedDescriptionKey:"Files are limited to 2 MB."]) }
                try fm.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
                try content.write(to:url,atomically:true,encoding:.utf8)
                refreshFiles()
                openFile(path)
                response["created"] = path
            case "create_folder":
                let path = request["path"] as? String ?? ""
                let url = try appBridgeResolve(path,missing:true)
                try fm.createDirectory(at:url,withIntermediateDirectories:true)
                refreshFiles()
                response["created"] = path
            case "delete_file":
                let path = request["path"] as? String ?? ""
                guard path != "project.lino" else { throw NSError(domain:"LinoAppBridge",code:2,userInfo:[NSLocalizedDescriptionKey:"The project manifest cannot be deleted through MCP."]) }
                let url = try appBridgeResolve(path)
                try fm.removeItem(at:url)
                if selectedFile == path { selectedFile = nil; editorText = "" }
                refreshFiles()
                response["deleted"] = path
            case "rename_file":
                let source = try appBridgeResolve(request["path"] as? String ?? "")
                let destinationPath = request["newPath"] as? String ?? ""
                let destination = try appBridgeResolve(destinationPath,missing:true)
                try fm.createDirectory(at:destination.deletingLastPathComponent(),withIntermediateDirectories:true)
                try fm.moveItem(at:source,to:destination)
                if selectedFile == request["path"] as? String { selectedFile = destinationPath }
                refreshFiles()
                response["renamedTo"] = destinationPath
            case "select_object":
                selectedObject = request["name"] as? String ?? selectedObject
                response["selectedObject"] = selectedObject
            case "add_object":
                let type = request["type"] as? String ?? "mesh"
                let mesh = request["mesh"] as? String ?? "cube"
                addObject(type,mesh:mesh)
                response["selectedObject"] = selectedObject
            case "set_transform":
                let name = request["name"] as? String ?? selectedObject
                selectedObject = name
                func vector(_ key:String,_ fallback:[Double]) throws -> [Double] {
                    guard let values = request[key] as? [NSNumber], values.count == 3 else { return fallback }
                    let numbers = values.map(\.doubleValue)
                    guard numbers.allSatisfy({$0.isFinite && abs($0) <= 1_000_000}) else { throw NSError(domain:"LinoAppBridge",code:3,userInfo:[NSLocalizedDescriptionKey:"Invalid transform vector."]) }
                    return numbers
                }
                if request["position"] != nil { transformPosition = try vector("position",transformPosition) }
                if request["rotation"] != nil { transformRotation = try vector("rotation",transformRotation) }
                if request["scale"] != nil { transformScale = try vector("scale",transformScale) }
                persistSelectedTransform()
                response["name"] = selectedObject
            case "preview":
                let enabled = request["enabled"] as? Bool ?? true
                playing = enabled
                status = enabled ? "Game preview running" : "Editor mode"
                log(enabled ? "[GAME] Preview started." : "[GAME] Preview stopped.")
                response["playing"] = playing
            case "build":
                let raw = request["target"] as? String ?? "macOS"
                guard let target = EngineBuildTarget(rawValue:raw) else { throw NSError(domain:"LinoAppBridge",code:4,userInfo:[NSLocalizedDescriptionKey:"Target must be macOS, windows, android or iPhone."]) }
                build(for:target)
                response["accepted"] = true
                response["target"] = raw
            case "run_game":
                try runGame()
                response["accepted"] = true
            case "export":
                let raw = request["target"] as? String ?? "dmg"
                guard let target = EngineExport(rawValue:raw) else { throw NSError(domain:"LinoAppBridge",code:5,userInfo:[NSLocalizedDescriptionKey:"Target must be dmg, exe, apk or ipa."]) }
                exportTarget = target
                chooseExportFolder()
                response["accepted"] = true
                response["target"] = raw
            case "console":
                let message = request["message"] as? String ?? ""
                log("[AI] " + message)
                response["logged"] = true
            default:
                throw NSError(domain:"LinoAppBridge",code:6,userInfo:[NSLocalizedDescriptionKey:"Unsupported Lino app action: " + action])
            }
        } catch {
            response["ok"] = false
            response["error"] = error.localizedDescription
        }
        let responseURL = bridgeRoot.appendingPathComponent(".lino-app-response.json")
        if let bytes = try? JSONSerialization.data(withJSONObject:response,options:[.sortedKeys]) {
            try? bytes.write(to:responseURL,options:.atomic)
        }
        publishAppBridgeStatus()
    }

    private func appBridgeResolve(_ path:String,missing:Bool = false) throws -> URL {
        guard !path.isEmpty, !path.hasPrefix("/"), !path.split(separator:"/",omittingEmptySubsequences:false).contains(".."), !path.split(separator:"/",omittingEmptySubsequences:false).contains("") else {
            throw NSError(domain:"LinoAppBridge",code:7,userInfo:[NSLocalizedDescriptionKey:"Use a safe relative project path."])
        }
        let url = projectURL.appendingPathComponent(path).standardizedFileURL
        guard url.path.hasPrefix(projectURL.standardizedFileURL.path + "/") else { throw NSError(domain:"LinoAppBridge",code:8,userInfo:[NSLocalizedDescriptionKey:"Path escapes the project."]) }
        if !missing && !fm.fileExists(atPath:url.path) { throw NSError(domain:"LinoAppBridge",code:9,userInfo:[NSLocalizedDescriptionKey:"File not found: " + path]) }
        if fm.fileExists(atPath:url.path) {
            let resolved = url.resolvingSymlinksInPath().standardizedFileURL
            guard resolved.path.hasPrefix(projectURL.standardizedFileURL.path + "/") else { throw NSError(domain:"LinoAppBridge",code:11,userInfo:[NSLocalizedDescriptionKey:"Symlink escapes the project."]) }
        } else if missing {
            let parent = url.deletingLastPathComponent().resolvingSymlinksInPath().standardizedFileURL
            guard parent.path == projectURL.standardizedFileURL.path || parent.path.hasPrefix(projectURL.standardizedFileURL.path + "/") else { throw NSError(domain:"LinoAppBridge",code:12,userInfo:[NSLocalizedDescriptionKey:"Parent path escapes the project."]) }
        }
        return url
    }

    private func safeProjectName(_ raw:String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn:"-_"))
        let value = String(raw.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }).trimmingCharacters(in:CharacterSet(charactersIn:"-_"))
        return String((value.isEmpty ? "NewGame" : value).prefix(64))
    }

    var engineRoot: URL {
        if let root = ProcessInfo.processInfo.environment["LUQENGINE_ROOT"] { return URL(fileURLWithPath: root) }
        if let bundled = Bundle.main.resourceURL?.appendingPathComponent("Engine"),
           fm.fileExists(atPath: bundled.appendingPathComponent("scripts/export.sh").path) { return bundled }
        return URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    func makeStarter(at url: URL, name: String) throws {
        if fm.fileExists(atPath: url.appendingPathComponent("project.lino").path) { return }
        for folder in ["Scenes","Scripts","Assets/Imported","Materials","Build"] {
            try fm.createDirectory(at: url.appendingPathComponent(folder), withIntermediateDirectories: true)
        }
        let packageID = "com.lino.games." + name.lowercased().map { $0.isLetter || $0.isNumber ? $0 : "-" }.reduce(into: "") { $0.append($1) }.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let manifest: [String: Any] = ["format":"lino-project","version":1,"name":name,"engine":"Lino",
            "package":["identifier":packageID,"version":"1.0.0","entryScene":"Scenes/Main.luqscene"],
            "rendering":["pipeline":"pbr","toneMapping":"aces","shadows":true],
            "gameplay":["entryScene":"Scenes/Main.luqscene","fixedUpdateHz":60]]
        let scene: [String: Any] = ["format":"luqscene","version":1,"name":"Main","objects":[
            ["id":"camera","name":"Main Camera","type":"camera","position":[0,2.2,6]],
            ["id":"sun","name":"Sun","type":"directional_light","intensity":4.0,"shadows":true],
            ["id":"ground","name":"Ground","type":"mesh","mesh":"builtin:plane"],
            ["id":"player","name":"Player","type":"character","controller":"Scripts/PlayerController.cpp","position":[0,1,0]],
            ["id":"objective","name":"First Objective","type":"trigger","position":[0,0.5,-5]]]]
        try writeJSON(manifest, url.appendingPathComponent("project.lino"))
        try writeJSON(scene, url.appendingPathComponent("Scenes/Main.luqscene"))
        let cpp = "#include <algorithm>\nnamespace game {\nstruct PlayerInput { float x; float z; bool jump; };\nstruct PlayerState { float x=0,y=0,z=0,vy=0; bool grounded=true; };\nvoid update(PlayerState& p,const PlayerInput& i,float dt){p.x+=i.x*4.5f*dt;p.z+=i.z*4.5f*dt;if(i.jump&&p.grounded){p.vy=5;p.grounded=false;}p.vy-=9.81f*dt;p.y+=p.vy*dt;if(p.y<0){p.y=0;p.vy=0;p.grounded=true;}}\n}\n"
        try cpp.write(to: url.appendingPathComponent("Scripts/PlayerController.cpp"), atomically: true, encoding: .utf8)
        let cmake = "cmake_minimum_required(VERSION 3.24)\nproject(" + name + " LANGUAGES CXX)\nadd_library(" + name + "Logic STATIC Scripts/PlayerController.cpp)\nadd_executable(Game Scripts/LinoGame.cpp)\ntarget_link_libraries(Game PRIVATE " + name + "Logic)\ntarget_compile_features(" + name + "Logic PUBLIC cxx_std_20)\ntarget_compile_features(Game PRIVATE cxx_std_20)\n"
        try cmake.write(to: url.appendingPathComponent("CMakeLists.txt"), atomically: true, encoding: .utf8)
        let gameMain = "#include <iostream>\nint main(){std::cout << \"Lino game booted. Add your gameplay loop in Scripts/PlayerController.cpp and connect it to your selected runtime target.\\n\";return 0;}\n"
        try gameMain.write(to: url.appendingPathComponent("Scripts/LinoGame.cpp"), atomically: true, encoding: .utf8)
        try ("# " + name + "\n\nLino game project.\n").write(to: url.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)
        try "# Asset licences\n\nRecord source, author and licence for imported assets.\n".write(to: url.appendingPathComponent("ASSET_LICENSES.md"), atomically: true, encoding: .utf8)
        try "# Game design\n\n## Core loop\n\n## Controls\n\n## Levels\n\n## Enemies\n\n## Progression\n\n## UI and audio\n".write(to: url.appendingPathComponent("GAME_DESIGN.md"), atomically: true, encoding: .utf8)
    }

    func writeJSON(_ value: [String: Any], _ url: URL) throws {
        let data = try JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted,.sortedKeys])
        try data.write(to: url, options: .atomic)
    }

    func rememberProject(_ url: URL) {
        let path = url.standardizedFileURL.path
        recentProjectPaths.removeAll { $0 == path }
        recentProjectPaths.insert(path, at: 0)
        recentProjectPaths = Array(recentProjectPaths.prefix(12))
        UserDefaults.standard.set(recentProjectPaths, forKey: recentProjectsKey)
    }

    @discardableResult
    func openRecentProject(_ path: String) -> Bool {
        do { try openProjectFolder(URL(fileURLWithPath: path, isDirectory: true)); return true }
        catch {
            recentProjectPaths.removeAll { $0 == path }
            UserDefaults.standard.set(recentProjectPaths, forKey: recentProjectsKey)
            log("Could not open recent project: " + error.localizedDescription)
            return false
        }
    }

    func createProject(named name: String) {
        let panel = NSOpenPanel()
        panel.title = "Choose a location for the new game"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let parent = panel.url else { return }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let clean = String(name.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }).trimmingCharacters(in: CharacterSet(charactersIn: "-_"))
        let folder = parent.appendingPathComponent(clean.isEmpty ? "NewGame" : clean)
        do {
            try makeStarter(at: folder, name: clean.isEmpty ? "NewGame" : clean)
            projectURL = folder
            projectName = folder.lastPathComponent
            activeScenePath = "Scenes/Main.luqscene"
            rememberProject(folder)
            refreshFiles()
            refreshSceneFiles()
            refreshSceneObjects()
            openFile("Scenes/Main.luqscene")
            log("Created game project at " + folder.path)
        } catch { log("Project creation failed: " + error.localizedDescription) }
    }

    @discardableResult
    func openProject() -> Bool {
        let panel = NSOpenPanel()
        panel.title = "Open Lino project"
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.folder, .zip, UTType(filenameExtension: "lino") ?? .data]
        guard panel.runModal() == .OK, let selected = panel.url else { return false }
        do {
            var folder = selected
            if ["zip", "lino"].contains(selected.pathExtension.lowercased()) {
                let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("Lino/Imported", isDirectory: true)
                try fm.createDirectory(at: support, withIntermediateDirectories: true)
                let destination = support.appendingPathComponent(URL(fileURLWithPath: selected.deletingPathExtension().lastPathComponent).lastPathComponent + "-" + UUID().uuidString, isDirectory: true)
                try fm.createDirectory(at: destination, withIntermediateDirectories: true)
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
                process.arguments = ["-x", "-k", selected.path, destination.path]
                try process.run()
                process.waitUntilExit()
                guard process.terminationStatus == 0 else { throw NSError(domain: "Lino", code: 4, userInfo: [NSLocalizedDescriptionKey: "Could not extract the project ZIP."]) }
                guard let resolved = locateProjectRoot(in: destination) else {
                    throw NSError(domain: "Lino", code: 5, userInfo: [NSLocalizedDescriptionKey: "The ZIP was extracted, but Lino could not find a readable project.lino JSON manifest. The extracted files were kept at " + destination.path])
                }
                folder = resolved
            } else if selected.lastPathComponent == "project.lino" {
                folder = selected.deletingLastPathComponent()
            } else if let resolved = locateProjectRoot(in: selected) {
                folder = resolved
            } else {
                throw NSError(domain: "Lino", code: 6, userInfo: [NSLocalizedDescriptionKey: "This folder has no readable project.lino manifest. Select the folder that contains project.lino, or a ZIP containing one."])
            }
            try openProjectFolder(folder)
            return true
        } catch {
            log("Project import rejected: " + error.localizedDescription)
            status = "Import rejected — not a valid Lino project"
            let alert = NSAlert()
            alert.messageText = "This is not a Lino project"
            alert.informativeText = error.localizedDescription + "\n\nA project folder or ZIP must contain a valid project.lino manifest. Nothing was opened."
            alert.alertStyle = .warning
            alert.addButton(withTitle: "OK")
            alert.runModal()
            return false
        }
    }

    @discardableResult
    func openProject(at url: URL) -> Bool {
        let folder = url.lastPathComponent == "project.lino" ? url.deletingLastPathComponent() : url
        do { try openProjectFolder(folder); return true }
        catch { log(error.localizedDescription); return false }
    }

    func locateProjectRoot(in selected: URL) -> URL? {
        let root = selected.standardizedFileURL
        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: root.path, isDirectory: &isDirectory), isDirectory.boolValue else { return nil }
        let direct = root.appendingPathComponent("project.lino")
        if isValidProjectManifest(at: direct) { return root }
        guard let enumerator = fm.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]) else { return nil }
        var matches: [(url: URL, depth: Int)] = []
        while let item = enumerator.nextObject() as? URL {
            if item.lastPathComponent == "project.lino", isValidProjectManifest(at: item) {
                let projectRoot = item.deletingLastPathComponent().standardizedFileURL
                let depth = projectRoot.pathComponents.count - root.pathComponents.count
                matches.append((projectRoot, depth))
            }
        }
        return matches.sorted { $0.depth < $1.depth }.first?.url
    }

    func isValidProjectManifest(at url: URL) -> Bool {
        guard let data = try? Data(contentsOf: url),
              let manifest = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        if let format = manifest["format"] as? String {
            if !["lino-project", "lino"].contains(format) { return false }
        } else if manifest["format"] != nil { return false }
        if let versionValue = manifest["version"] {
            guard let version = versionValue as? NSNumber,
                  CFGetTypeID(version) != CFBooleanGetTypeID(),
                  version.doubleValue == 1 else { return false }
        }
        let hasMarker = ["lino-project", "lino"].contains(manifest["format"] as? String ?? "")
            || manifest["engine"] as? String == "Lino"
            || manifest["package"] is [String: Any]
            || manifest["packageIdentifier"] is String
        guard hasMarker else { return false }
        if let name = manifest["name"] as? String, name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return false }
        if let package = manifest["package"] {
            guard let packageObject = package as? [String: Any] else { return false }
            if let identifier = packageObject["identifier"] as? String,
               identifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return false }
            if let entryScene = packageObject["entryScene"] as? String {
                let entryURL = URL(fileURLWithPath: entryScene)
                if entryURL.path.hasPrefix("/") || entryURL.pathComponents.contains("..") { return false }
            }
        }
        return true
    }

    func isValidSceneDocument(_ scene: [String: Any]) -> Bool {
        if let format = scene["format"] as? String, format != "luqscene" { return false }
        if scene["format"] != nil && !(scene["format"] is String) { return false }
        if let versionValue = scene["version"] {
            guard let version = versionValue as? NSNumber,
                  CFGetTypeID(version) != CFBooleanGetTypeID(),
                  version.doubleValue == 1 else { return false }
        }
        guard let objects = scene["objects"] as? [[String: Any]] else { return false }
        return objects.allSatisfy { $0 is [String: Any] }
    }

    func exportLinoPackage() {
        guard isValidProjectManifest(at: projectURL.appendingPathComponent("project.lino")) else {
            log("Cannot package this folder: a valid project.lino manifest is required.")
            return
        }
        let panel = NSSavePanel()
        panel.title = "Export Lino project package"
        panel.nameFieldStringValue = projectName + ".lino"
        panel.allowedContentTypes = [UTType(filenameExtension: "lino") ?? .data]
        guard panel.runModal() == .OK, let destination = panel.url else { return }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = ["-c", "-k", "--sequesterRsrc", "--keepParent", projectURL.path, destination.path]
        do {
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else {
                throw NSError(domain: "Lino", code: 41, userInfo: [NSLocalizedDescriptionKey: "Could not create the .lino archive."])
            }
            log("Exported Lino project package: " + destination.path)
            status = "Project package exported"
        } catch {
            log("Project package export failed: " + error.localizedDescription)
        }
    }

    func openProjectFolder(_ folder: URL) throws {
        guard let resolved = locateProjectRoot(in: folder) else {
            throw NSError(domain: "Lino", code: 3, userInfo: [NSLocalizedDescriptionKey: "No valid project.lino was found. The manifest must be JSON with format \"lino-project\" and version 1."])
        }
        let manifestURL = resolved.appendingPathComponent("project.lino")
        let data = try Data(contentsOf: manifestURL)
        let manifest = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        projectURL = resolved.standardizedFileURL
        if !appBridgeRoots.contains(projectURL) { appBridgeRoots.append(projectURL) }
        publishAppBridgeStatus()
        projectName = manifest["name"] as? String ?? folder.lastPathComponent
        rememberProject(projectURL)
        refreshFiles()
        let manifestPackage = manifest["package"] as? [String: Any]
        activeScenePath = manifestPackage?["entryScene"] as? String ?? "Scenes/Main.luqscene"
        refreshSceneFiles()
        refreshSceneObjects()
        selectedFile = nil
        editorText = ""
        status = "Opened " + projectName
        log("Opened " + folder.path)
    }

    func refreshFiles() {
        var list: [String] = []
        if let e = fm.enumerator(at: projectURL, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles,.skipsPackageDescendants]) {
            for case let file as URL in e {
                if [".git",".build","node_modules","DerivedData"].contains(file.lastPathComponent) { e.skipDescendants(); continue }
                if (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true {
                    list.append(String(file.path.dropFirst(projectURL.path.count + 1)))
                }
                if list.count >= 1000 { break }
            }
        }
        files = list.sorted()
        refreshSceneFiles()
    }

    func refreshSceneFiles() {
        let discovered = files.filter { $0.hasPrefix("Scenes/") && $0.lowercased().hasSuffix(".luqscene") }.sorted()
        sceneFiles = discovered
        if !sceneFiles.contains(activeScenePath) { activeScenePath = sceneFiles.first ?? "Scenes/Main.luqscene" }
    }

    func openScene(_ path: String) {
        guard sceneFiles.contains(path), fm.fileExists(atPath: projectURL.appendingPathComponent(path).path) else {
            log("Scene file not found: " + path)
            return
        }
        activeScenePath = path
        refreshSceneObjects()
        selectedObject = sceneObjects.first ?? ""
        status = "Opened scene " + URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
        log("Scene switched to " + path)
    }

    func openFile(_ path: String) {
        let root = projectURL.resolvingSymlinksInPath().standardizedFileURL
        let url = projectURL.appendingPathComponent(path).resolvingSymlinksInPath().standardizedFileURL
        guard url.path.hasPrefix(root.path + "/"),
              let data = try? Data(contentsOf: url), data.count <= 2_000_000,
              let text = String(data: data, encoding: .utf8) else {
            log("Cannot open this file as UTF-8 text: " + path)
            return
        }
        selectedFile = path
        editorText = text
        status = "Editing " + path
    }

    func save() {
        guard let path = selectedFile else { return }
        let root = projectURL.resolvingSymlinksInPath().standardizedFileURL
        let url = projectURL.appendingPathComponent(path).resolvingSymlinksInPath().standardizedFileURL
        guard url.path.hasPrefix(root.path + "/") else {
            log("Save rejected: file path resolves outside the project.")
            return
        }
        do {
            try editorText.write(to: url, atomically: true, encoding: .utf8)
            status = "Saved"
            log("Saved " + path)
            refreshFiles()
        } catch { log("Save failed: " + error.localizedDescription) }
    }


    func createFolder() {
        let alert = NSAlert()
        alert.messageText = "Create project folder"
        alert.informativeText = "Enter a folder path relative to the project root."
        let field = NSTextField(string: "Assets/Audio")
        field.frame = NSRect(x: 0, y: 0, width: 280, height: 24)
        alert.accessoryView = field
        alert.addButton(withTitle: "Create")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let relative = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !relative.isEmpty, !relative.hasPrefix("/"), !relative.split(separator: "/").contains("..") else {
            log("Folder path must stay inside the project.")
            return
        }
        do {
            try fm.createDirectory(at: projectURL.appendingPathComponent(relative), withIntermediateDirectories: true)
            refreshFiles()
            log("Created folder " + relative)
        } catch { log("Folder creation failed: " + error.localizedDescription) }
    }

    func createFile(at rawPath: String) {
        let path = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty, !path.hasPrefix("/"), !path.split(separator: "/", omittingEmptySubsequences: false).contains(".."),
              !path.split(separator: "/", omittingEmptySubsequences: false).contains(where: { $0.isEmpty }) else {
            log("Use a valid relative file path inside the project.")
            return
        }
        let url = projectURL.appendingPathComponent(path).standardizedFileURL
        guard url.path.hasPrefix(projectURL.standardizedFileURL.path + "/") else {
            log("File path escapes the project.")
            return
        }
        do {
            guard !fm.fileExists(atPath: url.path) else {
                throw NSError(domain: "Lino", code: 21, userInfo: [NSLocalizedDescriptionKey: "That file already exists."])
            }
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let ext = url.pathExtension.lowercased()
            let starter: String
            if ext == "cpp" {
                starter = "#include <iostream>\n\nvoid update(float deltaTime) {\n}\n"
            } else if ext == "cs" {
                starter = "namespace LinoGame;\n\npublic sealed class NewFile\n{\n    public void Update(float deltaTime)\n    {\n    }\n}\n"
            } else if ext == "json" {
                starter = "{}\n"
            } else {
                starter = ""
            }
            try starter.write(to: url, atomically: true, encoding: .utf8)
            refreshFiles()
            activeScenePath = path
            refreshSceneFiles()
            refreshSceneObjects()
            selectedObject = sceneObjects.first ?? ""
            openFile(path)
            log("Created " + path)
        } catch { log("File creation failed: " + error.localizedDescription) }
    }

    func createScript(language: String = "cpp") {
        let ext = ["cs","lua","java","kt"].contains(language) ? language : "cpp"
        let path = "Scripts/NewScript." + ext
        let url = projectURL.appendingPathComponent(path)
        if !fm.fileExists(atPath: url.path) {
            try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let source: String
            switch ext {
            case "cs": source = "namespace LinoGame;\n\npublic sealed class NewScript\n{\n    public void Update(float deltaTime)\n    {\n    }\n}\n"
            case "lua": source = "local NewScript = {}\n\nfunction NewScript.update(deltaTime)\nend\n\nreturn NewScript\n"
            case "java": source = "public final class NewScript {\n    public void update(float deltaTime) {\n    }\n}\n"
            case "kt": source = "class NewScript {\n    fun update(deltaTime: Float) {\n    }\n}\n"
            default: source = "#include <cstdint>\n\nnamespace lino {\nstruct NewScript {\n    void update(float deltaTime) {\n    }\n};\n}\n"
            }
            try? source.write(to: url, atomically: true, encoding: .utf8)
            if ext == "cs" {
                let project = #"<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><OutputType>Exe</OutputType><TargetFramework>net8.0</TargetFramework><ImplicitUsings>enable</ImplicitUsings><Nullable>enable</Nullable></PropertyGroup></Project>"#
                try? project.write(to: projectURL.appendingPathComponent("Scripts/LinoScripts.csproj"), atomically: true, encoding: .utf8)
            }
        }
        refreshFiles()
        openFile(path)
    }

    func createRobloxProject(named rawName: String) {
        let panel = NSOpenPanel()
        panel.title = "Choose a location for the Roblox Lua project"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let parent = panel.url else { return }
        let name = safeProjectName(rawName.isEmpty ? "RobloxGame" : rawName)
        let root = parent.appendingPathComponent(name, isDirectory: true)
        do {
            try fm.createDirectory(at: root.appendingPathComponent("Scenes"), withIntermediateDirectories: true)
            try fm.createDirectory(at: root.appendingPathComponent("src/server"), withIntermediateDirectories: true)
            try fm.createDirectory(at: root.appendingPathComponent("src/client"), withIntermediateDirectories: true)
            try fm.createDirectory(at: root.appendingPathComponent("src/shared"), withIntermediateDirectories: true)
            try fm.createDirectory(at: root.appendingPathComponent("assets"), withIntermediateDirectories: true)
            let manifest: [String: Any] = ["format":"lino-project","version":1,"name":name,"engine":"Lino","projectType":"roblox-luau","package":["identifier":"com.lino.roblox." + name.lowercased(),"version":"1.0.0","entryScene":"Scenes/Main.luqscene"]]
            try writeJSON(manifest, root.appendingPathComponent("project.lino"))
            let scene: [String: Any] = ["format":"luqscene","version":1,"name":"Main","objects":[["id":"camera","name":"Main Camera","type":"camera","position":[0,3,8]],["id":"sun","name":"Sun","type":"directional_light"],["id":"ground","name":"Ground","type":"mesh","mesh":"builtin:plane"]]]
            try writeJSON(scene, root.appendingPathComponent("Scenes/Main.luqscene"))
            let rojo = #"{"name":"\#(name)","tree":{"$className":"DataModel","ReplicatedStorage":{"$path":"src/shared"},"ServerScriptService":{"$path":"src/server"},"StarterPlayer":{"StarterPlayerScripts":{"$path":"src/client"}}}}"#
            try rojo.write(to: root.appendingPathComponent("default.project.json"), atomically: true, encoding: .utf8)
            let server = "local Players = game:GetService(\"Players\")\n\nPlayers.PlayerAdded:Connect(function(player)\n    print(player.Name .. \" joined the game\")\nend)\n"
            try server.write(to: root.appendingPathComponent("src/server/Main.server.lua"), atomically: true, encoding: .utf8)
            let client = "local Players = game:GetService(\"Players\")\nlocal player = Players.LocalPlayer\nprint(\"Welcome, \" .. player.Name)\n"
            try client.write(to: root.appendingPathComponent("src/client/Main.client.lua"), atomically: true, encoding: .utf8)
            let shared = "local GameConfig = {\n    WalkSpeed = 16,\n}\n\nreturn GameConfig\n"
            try shared.write(to: root.appendingPathComponent("src/shared/GameConfig.lua"), atomically: true, encoding: .utf8)
            let readme = "# \(name) - Roblox experience\n\nThis is a Roblox Luau project. Open this folder in Lino to edit scripts. Install Rojo and Roblox Studio to sync and publish.\n\nServer: src/server\nClient: src/client\nShared: src/shared\n\nRojo can build an editable XML place as \(name).rbxlx. For Roblox binary .rbxl, open the place in Roblox Studio and use File > Save to File. Rojo's standard build output is .rbxlx, not binary .rbxl.\n"
            try readme.write(to: root.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)
            try openProjectFolder(root)
            log("Created Roblox Luau project. Install Rojo and Roblox Studio to build and convert the place.")
        } catch { log("Roblox project creation failed: " + error.localizedDescription) }
    }

    func createScene() {
        var index = 1
        var path = "Scenes/Level" + String(index) + ".luqscene"
        while fm.fileExists(atPath: projectURL.appendingPathComponent(path).path) { index += 1; path = "Scenes/Level" + String(index) + ".luqscene" }
        let scene: [String: Any] = ["format":"luqscene","version":1,"name":"Level",
            "objects":[["id":UUID().uuidString,"name":"Main Camera","type":"camera"],
                      ["id":UUID().uuidString,"name":"Sun","type":"directional_light"],
                      ["id":UUID().uuidString,"name":"Ground","type":"mesh","mesh":"builtin:plane"],
                      ["id":UUID().uuidString,"name":"Player","type":"character","mesh":"builtin:capsule","position":[0,0.9,0]]]]
        do {
            try writeJSON(scene, projectURL.appendingPathComponent(path))
            refreshFiles()
            activeScenePath = path
            refreshSceneFiles()
            refreshSceneObjects()
            selectedObject = sceneObjects.first ?? ""
            openFile(path)
            log("Created " + path)
        } catch { log(error.localizedDescription) }
    }

    func addObject(_ type: String, mesh: String = "cube") {
        let url = projectURL.appendingPathComponent(activeScenePath)
        do {
            let data = try Data(contentsOf: url)
            guard var scene = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
            var objects = scene["objects"] as? [[String: Any]] ?? []
            let name = type.capitalized + " " + String(objects.count + 1)
            objects.append(["id":UUID().uuidString,"name":name,"type":type,"mesh":mesh,"position":[0,1,0]])
            scene["objects"] = objects
            try writeJSON(scene, url)
            refreshFiles()
            refreshSceneObjects()
            openFile(activeScenePath)
            selectedObject = name
            log("Added " + name)
        } catch { log(error.localizedDescription) }
    }

    func importAssets() {
        let panel = NSOpenPanel()
        panel.title = "Import game assets"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        let destination = projectURL.appendingPathComponent("Assets/Imported")
        do {
            try fm.createDirectory(at: destination, withIntermediateDirectories: true)
            for source in panel.urls {
                var target = destination.appendingPathComponent(source.lastPathComponent)
                if fm.fileExists(atPath: target.path) { target = destination.appendingPathComponent(UUID().uuidString + "-" + source.lastPathComponent) }
                try fm.copyItem(at: source, to: target)
                log("Imported " + source.lastPathComponent)
            }
            refreshFiles()
        } catch { log(error.localizedDescription) }
    }

    func refreshSceneObjects() {
        let url = projectURL.appendingPathComponent(activeScenePath)
        guard let data = try? Data(contentsOf: url),
              let scene = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              isValidSceneDocument(scene),
              let objects = scene["objects"] as? [[String: Any]] else {
            log("Scene rejected: invalid format or unsupported version at " + activeScenePath)
            return
        }
        let names = objects.compactMap { $0["name"] as? String }
        if !names.isEmpty { sceneObjects = names }
        loadSelectedTransform()
    }

    func transformValue(_ component: String, axis: String) -> String {
        let index = ["X": 0, "Y": 1, "Z": 2][axis] ?? 0
        let values = component == "Position" ? transformPosition : component == "Rotation" ? transformRotation : transformScale
        return String(format: "%.3f", values[index])
    }

    func setTransformValue(_ component: String, axis: String, value: String) {
        let index = ["X": 0, "Y": 1, "Z": 2][axis] ?? 0
        guard let number = Double(value.replacingOccurrences(of: ",", with: ".")), number.isFinite else { return }
        if component == "Position" { transformPosition[index] = number }
        else if component == "Rotation" { transformRotation[index] = number }
        else { transformScale[index] = number }
        persistSelectedTransform()
    }

    func moveSelectedBy(dx: Double, dy: Double) {
        transformPosition[0] += dx
        transformPosition[1] += dy
        persistSelectedTransform()
    }

    func loadSelectedTransform() {
        let url = projectURL.appendingPathComponent(activeScenePath)
        guard let data = try? Data(contentsOf: url),
              let scene = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              isValidSceneDocument(scene),
              let objects = scene["objects"] as? [[String: Any]],
              let object = objects.first(where: { ($0["name"] as? String) == selectedObject }) else { return }
        func vector(_ key: String, fallback: [Double]) -> [Double] {
            guard let values = object[key] as? [NSNumber], values.count >= 3 else { return fallback }
            return Array(values.prefix(3)).map(\.doubleValue)
        }
        transformPosition = vector("position", fallback: [0, 0, 0])
        transformRotation = vector("rotation", fallback: [0, 0, 0])
        loadingObjectProperties = true
        transformScale = vector("scale", fallback: [1, 1, 1])
        let material = object["material"] as? [String: Any] ?? [:]
        metallic = (material["metallic"] as? NSNumber)?.doubleValue ?? 0.15
        roughness = (material["roughness"] as? NSNumber)?.doubleValue ?? 0.42
        loadingObjectProperties = false
    }

    func persistSelectedMaterial() {
        let url = projectURL.appendingPathComponent(activeScenePath)
        do {
            let data = try Data(contentsOf: url)
            guard var scene = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  var objects = scene["objects"] as? [[String: Any]],
                  let index = objects.firstIndex(where: { ($0["name"] as? String) == selectedObject }) else { return }
            var material = objects[index]["material"] as? [String: Any] ?? [:]
            material["metallic"] = min(1, max(0, metallic))
            material["roughness"] = min(1, max(0, roughness))
            objects[index]["material"] = material
            scene["objects"] = objects
            try writeJSON(scene, url)
        } catch { log("Material save failed: " + error.localizedDescription) }
    }

    func persistSelectedTransform() {
        let url = projectURL.appendingPathComponent(activeScenePath)
        do {
            let data = try Data(contentsOf: url)
            guard var scene = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  var objects = scene["objects"] as? [[String: Any]],
                  let index = objects.firstIndex(where: { ($0["name"] as? String) == selectedObject }) else { return }
            objects[index]["position"] = transformPosition
            objects[index]["rotation"] = transformRotation
            objects[index]["scale"] = transformScale
            scene["objects"] = objects
            try writeJSON(scene, url)
            status = "Transform saved"
        } catch { log("Transform save failed: " + error.localizedDescription) }
    }

    func togglePreview() {
        if playing { stopPreview(); return }
        let executable = Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/Engine/bin/LinoPlayer")
        guard fm.isExecutableFile(atPath: executable.path) else { status = "Raylib playtest runtime is missing. Rebuild Lino."; log(status); return }
        let process = Process()
        process.executableURL = executable
        process.arguments = [projectURL.path]
        process.currentDirectoryURL = projectURL
        process.terminationHandler = { [weak self] _ in
            Task { @MainActor in
                guard let self, self.playtestProcess === process else { return }
                self.playtestProcess = nil
                self.playing = false
                self.status = "Editor mode"
            }
        }
        do {
            try process.run()
            playtestProcess = process
            playing = true
            status = "Raylib playtest running"
            log("Started the Raylib runtime used by exported games.")
        } catch { status = "Could not start Raylib playtest: " + error.localizedDescription; log(status) }
    }

    func stopPreview() {
        guard playing || playtestProcess != nil else { return }
        if let process = playtestProcess, process.isRunning { process.terminate() }
        playtestProcess = nil
        playing = false
        status = "Editor mode"
        log("Stopped Raylib playtest.")
    }

    func saveBrief() {
        do {
            try gameBrief.write(to: projectURL.appendingPathComponent("GAME_DESIGN.md"), atomically: true, encoding: .utf8)
            refreshFiles()
            log("Saved GAME_DESIGN.md")
        } catch { log(error.localizedDescription) }
    }

    func toolPath(_ name: String) -> String? {
        let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
        let candidates = path.split(separator: ":").map { String($0) + "/" + name } + [
            "/opt/homebrew/bin/" + name,
            "/usr/local/bin/" + name,
            "/opt/local/bin/" + name,
            "/usr/local/share/dotnet/" + name,
            "/opt/homebrew/share/dotnet/" + name,
            "/usr/bin/" + name
        ]
        return candidates.first { fm.isExecutableFile(atPath: $0) }
    }

    func validateProject() {
        var issues: [String] = []
        let manifest = projectURL.appendingPathComponent("project.lino")
        if !fm.fileExists(atPath: manifest.path) {
            issues.append("Missing project.lino manifest")
        } else if !isValidProjectManifest(at: manifest) {
            issues.append("project.lino is invalid or uses an unsupported format version")
        }
        let scenes = files.filter { $0.hasPrefix("Scenes/") && $0.hasSuffix(".luqscene") }
        if scenes.isEmpty { issues.append("No scenes found in Scenes/") }
        for path in scenes {
            let url = projectURL.appendingPathComponent(path)
            guard let data = try? Data(contentsOf: url),
                  let scene = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  isValidSceneDocument(scene),
                  let objects = scene["objects"] as? [[String: Any]] else {
                issues.append("Invalid scene: " + path)
                continue
            }
            for object in objects {
                if let asset = object["asset"] as? String, !asset.isEmpty,
                   !asset.hasPrefix("builtin:"),
                   !fm.fileExists(atPath: projectURL.appendingPathComponent(asset).path) {
                    issues.append("Missing asset in \(path): \(asset)")
                }
            }
        }
        let result = issues.isEmpty ? "Project validation passed. \(scenes.count) scene(s) checked." : "Project validation found \(issues.count) issue(s):\\n" + issues.joined(separator: "\\n")
        log(result)
        status = issues.isEmpty ? "Project valid" : "Project has issues"
    }

    func auditAssets() {
        let assetFiles = files.filter { $0.hasPrefix("Assets/") }
        var total: Int64 = 0
        var sizes: [(String, Int64)] = []
        var names: [String: [String]] = [:]
        for path in assetFiles {
            let url = projectURL.appendingPathComponent(path)
            let size = Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
            total += size
            sizes.append((path, size))
            names[url.lastPathComponent.lowercased(), default: []].append(path)
        }
        let largest = sizes.sorted { $0.1 > $1.1 }.prefix(10)
        let duplicates = names.filter { $0.value.count > 1 }
        var lines = ["Asset audit: \(assetFiles.count) files, \(ByteCountFormatter.string(fromByteCount: total, countStyle: .file)) total."]
        lines.append("Largest assets:")
        lines += largest.map { "\($0.0): \(ByteCountFormatter.string(fromByteCount: $0.1, countStyle: .file))" }
        if duplicates.isEmpty { lines.append("Duplicate filenames: none") }
        else { lines.append("Duplicate filenames:"); lines += duplicates.keys.sorted().map { "\($0): \(duplicates[$0]!.joined(separator: ", "))" } }
        log(lines.joined(separator: "\\n"))
        status = "Asset audit complete"
    }

    func scanBuildDependencies() {
        let checks: [(String,String)] = [("CMake","cmake"),(".NET SDK","dotnet"),("Java JDK","java"),("Gradle","gradle"),("Rojo","rojo"),("Roblox Studio CLI"," RobloxStudio")]
        var lines = ["Installed build tools for this Mac:"]
        for (label, executable) in checks {
            if executable == " RobloxStudio" {
                let found = ["/Applications/RobloxStudio.app","/Applications/Roblox.app"].contains { fm.fileExists(atPath:$0) }
                lines.append("\(label): " + (found ? "FOUND" : "not found"))
            } else if let path = toolPath(executable) {
                lines.append("\(label): FOUND — \(path)")
            } else {
                lines.append("\(label): not found")
            }
        }
        let sdk = ProcessInfo.processInfo.environment["ANDROID_HOME"] ?? ProcessInfo.processInfo.environment["ANDROID_SDK_ROOT"] ?? (NSHomeDirectory() + "/Library/Android/sdk")
        lines.append("Android SDK: " + (fm.fileExists(atPath:sdk) ? "FOUND — \(sdk)" : "not found"))
        log(lines.joined(separator:"\n"))
        status = "Dependency scan complete"
    }

    func build(for target: EngineBuildTarget) {
        if target != .macOS {
            exportTarget = target == .windows ? .exe : target == .android ? .apk : .ipa
            chooseExportFolder()
            return
        }
        guard fm.fileExists(atPath: projectURL.appendingPathComponent("project.lino").path) else {
            log("Build stopped: project.lino package manifest is missing.")
            status = "Project manifest missing"
            return
        }
        switch target {
        case .macOS:
            if let project = files.first(where: { $0.hasSuffix(".csproj") }) {
                guard let dotnet = toolPath("dotnet") else {
                    let alert = NSAlert()
                    alert.messageText = ".NET SDK is required"
                    alert.informativeText = "Install the .NET SDK now with Homebrew? You can also download it from dotnet.microsoft.com."
                    alert.addButton(withTitle:"Install .NET SDK")
                    alert.addButton(withTitle:"Open Download Page")
                    alert.addButton(withTitle:"Cancel")
                    let choice = alert.runModal()
                    if choice == .alertFirstButtonReturn, let brew = toolPath("brew") {
                        run(["/bin/bash","-lc","\(brew) install dotnet"],directory:engineRoot)
                    } else if choice == .alertSecondButtonReturn, let url = URL(string:"https://dotnet.microsoft.com/download") {
                        NSWorkspace.shared.open(url)
                    }
                    status = ".NET SDK dependency missing"
                    return
                }
                run([dotnet, "build", project, "-c", "Debug"])
            } else if fm.fileExists(atPath: projectURL.appendingPathComponent("CMakeLists.txt").path) {
                guard let cmake = toolPath("cmake") else {
                    let alert = NSAlert()
                    alert.messageText = "CMake is required to build this game"
                    alert.informativeText = "Lino could not find CMake. Install it with Homebrew now? This requires Homebrew to be installed."
                    alert.addButton(withTitle: "Install CMake")
                    alert.addButton(withTitle: "Cancel")
                    if alert.runModal() == .alertFirstButtonReturn {
                        if let brew = toolPath("brew") {
                            run(["/bin/bash","-lc","\(brew) install cmake"],directory:engineRoot)
                        } else if let url = URL(string:"https://brew.sh") {
                            NSWorkspace.shared.open(url)
                            log("Install Homebrew, then run brew install cmake.")
                        }
                    } else {
                        log("CMake dependency missing.")
                        status = "CMake dependency missing"
                    }
                    return
                }
                let command = cmake + " -S . -B .luqbuild -DCMAKE_BUILD_TYPE=Debug && " + cmake + " --build .luqbuild --parallel 2"
                run(["/bin/bash", "-c", command])
            } else if fm.fileExists(atPath: projectURL.appendingPathComponent("Package.swift").path) {
                guard let swift = toolPath("swift") else {
                    let alert = NSAlert()
                    alert.messageText = "Apple command-line tools are required"
                    alert.informativeText = "Install Xcode Command Line Tools now? macOS will show Apple's installer."
                    alert.addButton(withTitle:"Install Command Line Tools")
                    alert.addButton(withTitle:"Cancel")
                    if alert.runModal() == .alertFirstButtonReturn {
                        run(["/usr/bin/xcode-select","--install"],directory:engineRoot)
                    }
                    status = "Swift toolchain dependency missing"
                    return
                }
                run([swift, "build", "-c", "debug"])
            } else {
                log("No macOS build configuration found. Add a CMakeLists.txt, .csproj or Package.swift.")
                status = "Build configuration needed"
            }
        case .windows:
            exportTarget = .exe
            chooseExportFolder()
        case .android:
            exportTarget = .apk
            chooseExportFolder()
        case .iPhone:
            exportTarget = .ipa
            chooseExportFolder()
        }
    }

    func runGame() throws {
        let candidates = ["Build/Game","Build/Game.app/Contents/MacOS/Game",".luqbuild/Game","build/Game","build/Debug/Game"]
        guard let executable = candidates.map({ projectURL.appendingPathComponent($0) }).first(where: { fm.isExecutableFile(atPath:$0.path) }) else {
            throw NSError(domain:"Lino",code:50,userInfo:[NSLocalizedDescriptionKey:"No built game executable was found. Build the project first, then run it."])
        }
        log("[GAME] Launching " + executable.lastPathComponent)
        run([executable.path],directory:projectURL)
    }

    func chooseExportOptions() {
        let panel = NSOpenPanel()
        panel.title = "Choose Xcode ExportOptions.plist"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.propertyList]
        if panel.runModal() == .OK { ipaExportOptionsURL = panel.url }
    }

    func prepareExportDependencies() -> Bool {
        let brew = toolPath("brew")
        let alert = NSAlert()
        switch exportTarget {
        case .roblox:
            guard toolPath("rojo") != nil else {
                alert.messageText = "Rojo is required for Roblox export"
                alert.informativeText = "Install Rojo with: brew install rojo. Then scan installed packages and export again."
                alert.addButton(withTitle: "Install Rojo")
                alert.addButton(withTitle: "Cancel")
                if alert.runModal() == .alertFirstButtonReturn, let brew { run(["/bin/bash", "-lc", "\(brew) install rojo"], directory: engineRoot) }
                return false
            }
            return true
        case .macosGame:
            guard toolPath("cmake") != nil else {
                alert.messageText = "CMake is required for Mac game export"
                alert.informativeText = "Install CMake with Homebrew, then export the standalone game again."
                alert.addButton(withTitle: brew == nil ? "Open CMake Download" : "Install CMake")
                alert.addButton(withTitle: "Cancel")
                if alert.runModal() == .alertFirstButtonReturn {
                    if let brew { run(["/bin/bash", "-lc", "\(brew) install cmake"], directory: engineRoot) }
                    else if let url = URL(string: "https://cmake.org/download/") { NSWorkspace.shared.open(url) }
                }
                return false
            }
            return true
        case .dmg:
            guard toolPath("hdiutil") != nil else {
                log("DMG export requires macOS and the hdiutil system utility.")
                return false
            }
            return true
        case .apk:
            let sdk = ProcessInfo.processInfo.environment["ANDROID_HOME"] ?? ProcessInfo.processInfo.environment["ANDROID_SDK_ROOT"]
            let sdkExists = sdk.map { fm.fileExists(atPath: $0) } ?? fm.fileExists(atPath: NSHomeDirectory() + "/Library/Android/sdk")
            let javaExists = toolPath("java") != nil
            if sdkExists && javaExists { return true }
            alert.messageText = "Android export tools are missing"
            alert.informativeText = "Lino needs the Android SDK and Java JDK. Install Android Studio and complete its SDK setup wizard. " + (javaExists ? "" : "A Java JDK is also required.")
            alert.addButton(withTitle: brew == nil ? "Open Android Studio" : "Install Android Studio")
            alert.addButton(withTitle: "Cancel")
            if alert.runModal() == .alertFirstButtonReturn {
                if let brew {
                    run(["/bin/bash", "-lc", "\(brew) install --cask android-studio && brew install openjdk"], directory: engineRoot)
                } else if let url = URL(string: "https://developer.android.com/studio") {
                    NSWorkspace.shared.open(url)
                }
            }
            return false
        case .ipa:
            guard toolPath("xcodebuild") != nil else {
                alert.messageText = "Xcode is required for iOS export"
                alert.informativeText = "Install Xcode, open it once, and install its iOS platform components. Apple signing and provisioning must also be configured in Xcode."
                alert.addButton(withTitle: "Open Xcode")
                alert.addButton(withTitle: "Cancel")
                if alert.runModal() == .alertFirstButtonReturn,
                   let url = URL(string: "https://apps.apple.com/app/xcode/id497799835") {
                    NSWorkspace.shared.open(url)
                }
                return false
            }
            return true
        case .exe:
            let cmakeMissing = toolPath("cmake") == nil
            let mingwMissing = toolPath("x86_64-w64-mingw32-g++") == nil
            if !cmakeMissing && !mingwMissing { return true }
            alert.messageText = "Windows export dependencies are missing"
            alert.informativeText = "Lino needs CMake and the MinGW-w64 cross-compiler to create a Windows .exe from macOS."
            alert.addButton(withTitle: brew == nil ? "Open Homebrew" : "Install Dependencies")
            alert.addButton(withTitle: "Cancel")
            if alert.runModal() == .alertFirstButtonReturn {
                if let brew {
                    let packages = [cmakeMissing ? "cmake" : nil, mingwMissing ? "mingw-w64" : nil].compactMap { $0 }.joined(separator: " ")
                    run(["/bin/bash", "-lc", "\(brew) install \(packages)"], directory: engineRoot)
                } else if let url = URL(string: "https://brew.sh") {
                    NSWorkspace.shared.open(url)
                }
            }
            return false
        }
    }

    func chooseExportFolder(fileName: String = "MyGame") {
        guard prepareExportDependencies() else { return }
        if exportTarget == .ipa && (ipaTeamID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || ipaSigningIdentity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || ipaExportOptionsURL == nil) {
            log("IPA export requires an Apple Developer Team ID, signing identity, and ExportOptions.plist. Sign in to your Apple Developer account in Xcode first.")
            status = "IPA signing settings required"
            return
        }
        let cleanName = fileName.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "/", with: "-")
        guard !cleanName.isEmpty else { log("Enter an output filename."); return }
        let panel = NSSavePanel()
        panel.title = "Save exported game"
        panel.nameFieldStringValue = cleanName + (exportTarget == .macosGame ? ".app" : exportTarget == .roblox ? ".rbxl" : exportTarget == .apk ? ".apk" : exportTarget == .ipa ? ".ipa" : exportTarget == .exe ? ".exe" : ".dmg")
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.allowedContentTypes = [exportTarget == .macosGame || exportTarget == .dmg ? (UTType(filenameExtension: "app") ?? .applicationBundle) : exportTarget == .roblox ? (UTType(filenameExtension: "rbxl") ?? .data) : exportTarget == .apk ? (UTType(filenameExtension: "apk") ?? .data) : exportTarget == .ipa ? (UTType(filenameExtension: "ipa") ?? .data) : (UTType(filenameExtension: "exe") ?? .data)]
        guard panel.runModal() == .OK, let destination = panel.url else { return }
        let script = engineRoot.appendingPathComponent("scripts/export.sh")
        guard fm.fileExists(atPath: script.path) else { log("Export script missing: " + script.path); return }
        let outputName = destination.deletingPathExtension().lastPathComponent
        let outputFolder = destination.deletingLastPathComponent()
        let args = [script.path, exportTarget.rawValue, projectURL.path, outputFolder.path]
        var environment = ["LINO_APP_PATH":Bundle.main.bundleURL.path, "LUQENGINE_APP_PATH":Bundle.main.bundleURL.path, "LINO_OUTPUT_NAME":outputName]
        if exportTarget == .ipa {
            environment["LINO_TEAM_ID"] = ipaTeamID
            environment["LINO_SIGNING_IDENTITY"] = ipaSigningIdentity
            environment["LINO_EXPORT_OPTIONS_PLIST"] = ipaExportOptionsURL?.path
        }
        run(args, directory: engineRoot, extraEnvironment: environment)
    }

    func run(_ arguments: [String], directory: URL? = nil, extraEnvironment: [String:String] = [:]) {
        guard !busy else { return }
        requestedPanel = "console"
        busy = true
        status = "Running build task…"
        log("$ " + arguments.joined(separator: " "))
        let folder = directory ?? projectURL
        let task = Task.detached(priority: .userInitiated) { () -> (Int32,String) in
            let process = Process()
            let pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = arguments
            process.currentDirectoryURL = folder
            process.standardOutput = pipe
            process.standardError = pipe
            var env = ProcessInfo.processInfo.environment
            let inheritedPath = env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
            env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/opt/local/bin:/usr/local/share/dotnet:/opt/homebrew/share/dotnet:" + inheritedPath
            for (key,value) in extraEnvironment { env[key] = value }
            process.environment = env
            let outputHandle = pipe.fileHandleForReading
            outputHandle.readabilityHandler = { handle in
                let data = handle.availableData
                if data.isEmpty {
                    handle.readabilityHandler = nil
                    return
                }
                if let chunk = String(data:data,encoding:.utf8), !chunk.isEmpty {
                    DispatchQueue.main.async { self.log(chunk.trimmingCharacters(in:.newlines)) }
                }
            }
            do {
                try process.run()
                process.waitUntilExit()
                outputHandle.readabilityHandler = nil
                return (process.terminationStatus,"")
            } catch {
                outputHandle.readabilityHandler = nil
                return (-1,error.localizedDescription)
            }
        }
        Task {
            let result = await task.value
            busy = false
            status = result.0 == 0 ? "Task completed" : "Task failed"
            if !result.1.isEmpty { log(result.1) }
            log(result.0 == 0 ? "[BUILD] Finished successfully." : "[BUILD] Process exited with code " + String(result.0))
        }
    }

    func mcpConfig() -> String {
        let binary = engineRoot.appendingPathComponent("bin/luqengine-mcp")
        let fallback = engineRoot.appendingPathComponent(".build/release/luqengine-mcp")
        let executable = fm.isExecutableFile(atPath: binary.path) ? binary.path : fallback.path
        let server: [String: Any] = ["command": executable, "args": [String](), "env": ["LUQENGINE_WORKSPACE": projectURL.path]]
        let config: [String: Any] = ["mcpServers": ["lino": server]]
        guard let data = try? JSONSerialization.data(withJSONObject: config, options: [.prettyPrinted, .sortedKeys]) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    func log(_ text: String) {
        output += "\n" + text
        if output.count > 24000 { output = String(output.suffix(18000)) }
        let line = ISO8601DateFormatter().string(from: Date()) + " " + text + "\n"
        let logURL = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Lino/Logs/editor.log")
        do {
            try fm.createDirectory(at: logURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            if !fm.fileExists(atPath: logURL.path) { fm.createFile(atPath: logURL.path, contents: nil) }
            let handle = try FileHandle(forWritingTo: logURL)
            try handle.seekToEnd()
            try handle.write(contentsOf: Data(line.utf8))
            try handle.close()
            let attributes = try fm.attributesOfItem(atPath: logURL.path)
            if ((attributes[.size] as? NSNumber)?.intValue ?? 0) > 1_000_000 {
                let contents = try Data(contentsOf: logURL)
                try contents.suffix(500_000).write(to: logURL, options: .atomic)
            }
        } catch {
            output += "\n[diagnostics] Could not persist log: " + error.localizedDescription
        }
    }
}

struct MetalViewport: NSViewRepresentable {
    func makeNSView(context: Context) -> MTKView {
        let view = MTKView()
        view.device = MTLCreateSystemDefaultDevice()
        view.clearColor = MTLClearColor(red: 0.035, green: 0.045, blue: 0.065, alpha: 1)
        view.colorPixelFormat = .bgra8Unorm
        view.preferredFramesPerSecond = 60
        view.delegate = context.coordinator
        context.coordinator.configure(view: view)
        return view
    }
    func updateNSView(_ nsView: MTKView, context: Context) {}
    func makeCoordinator() -> Renderer { Renderer() }
}
