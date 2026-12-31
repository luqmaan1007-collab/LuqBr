import AppKit
import SwiftUI

struct AIHubView: View {
    let projectURL: URL
    let mcpExecutableURL: URL
    @Environment(\.dismiss) private var dismiss
    @State private var provider = "ChatGPT / Codex"
    @State private var status = "Choose an assistant package to prepare."
    @State private var busy = false

    private var downloadsFolder: URL {
        FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Lino AI Connections", isDirectory: true)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles").font(.system(size: 28)).foregroundStyle(.purple)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Lino AI Assistant").font(.title2.bold())
                    Text("Connect a desktop AI assistant to your current Lino project.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }
            Picker("Assistant", selection: $provider) {
                Text("ChatGPT / Codex").tag("ChatGPT / Codex")
                Text("Claude Desktop").tag("Claude Desktop")
            }.pickerStyle(.segmented)
            GroupBox {
                VStack(alignment: .leading, spacing: 9) {
                    Label(provider == "Claude Desktop" ? "Claude Desktop Extension" : "ChatGPT Desktop and Codex MCP", systemImage: provider == "Claude Desktop" ? "sparkle" : "terminal")
                        .font(.headline)
                    if provider == "Claude Desktop" {
                        Text("Create a Claude Desktop MCP Bundle (.mcpb). Open the downloaded bundle and install it in Claude Desktop. Lino supplies the project folder as a required setup setting.")
                        Button {
                            preparePackage(kind: .claude)
                        } label: {
                            Label("Download Claude Desktop .mcpb", systemImage: "arrow.down.circle.fill")
                        }.buttonStyle(.borderedProminent).disabled(busy)
                    } else {
                        Text("Create a ZIP containing Lino's MCP executable, a Codex config.toml example, a ChatGPT Desktop setup guide and a project-scoped configuration template.")
                        Button {
                            preparePackage(kind: .codex)
                        } label: {
                            Label("Download ChatGPT / Codex ZIP", systemImage: "arrow.down.circle.fill")
                        }.buttonStyle(.borderedProminent).disabled(busy)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            GroupBox("Current project") {
                VStack(alignment: .leading, spacing: 5) {
                    Text(projectURL.path).font(.system(size: 10, design: .monospaced)).textSelection(.enabled)
                    Label(FileManager.default.fileExists(atPath: projectURL.appendingPathComponent("project.lino").path) ? "project.lino verified" : "project.lino missing", systemImage: "doc.badge.checkmark")
                        .font(.caption).foregroundStyle(FileManager.default.fileExists(atPath: projectURL.appendingPathComponent("project.lino").path) ? .green : .red)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            GroupBox {
                VStack(alignment: .leading, spacing: 7) {
                    Label("What this connection currently provides", systemImage: "info.circle").font(.headline)
                    Text("The bundled MCP server can inspect project files and send commands to the active C++ Lino Studio process. Live tools inspect the in-memory scene and viewport, select/create/delete objects, edit transforms, control the viewport camera, run mesh operations (subdivide, extrude, inset, bevel and planar UVs), and add/seek/play/stop transform animation.")
                    Text("Keep Lino Studio open on this exact project while using live_studio tools. The bridge uses project-local request/response files and executes commands on the editor's main thread. The integration controls Lino through its supported app and editor APIs. It does not inject arbitrary macOS mouse/keyboard events or access unrelated apps and private system data.")
                        .foregroundStyle(.orange)
                }.font(.caption).frame(maxWidth: .infinity, alignment: .leading)
            }
            if busy { ProgressView("Preparing package…") }
            Text(status).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            HStack {
                Button("Open Downloads Folder") {
                    try? FileManager.default.createDirectory(at: downloadsFolder, withIntermediateDirectories: true)
                    NSWorkspace.shared.open(downloadsFolder)
                }
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 620)
    }

    private enum PackageKind {
        case claude
        case codex
    }

    private func preparePackage(kind: PackageKind) {
        guard FileManager.default.fileExists(atPath: projectURL.appendingPathComponent("project.lino").path) else {
            status = "Cannot create a connection package: the selected project has no project.lino manifest."
            return
        }
        guard FileManager.default.isExecutableFile(atPath: mcpExecutableURL.path) else {
            status = "The Lino MCP executable is missing from this installation. Rebuild or reinstall Lino."
            return
        }
        busy = true
        status = "Preparing package…"
        let projectURL = self.projectURL
        let mcpExecutableURL = self.mcpExecutableURL
        let downloadsFolder = self.downloadsFolder
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let fm = FileManager.default
                try fm.createDirectory(at: downloadsFolder, withIntermediateDirectories: true)
                let name = kind == .claude ? "Lino-Claude-Desktop.mcpb" : "Lino-ChatGPT-Codex-MCP.zip"
                let output = downloadsFolder.appendingPathComponent(name)
                let staging = fm.temporaryDirectory.appendingPathComponent("LinoAI-\(UUID().uuidString)", isDirectory: true)
                try fm.createDirectory(at: staging, withIntermediateDirectories: true)
                defer { try? fm.removeItem(at: staging) }
                let serverFolder = staging.appendingPathComponent("server", isDirectory: true)
                try fm.createDirectory(at: serverFolder, withIntermediateDirectories: true)
                let server = serverFolder.appendingPathComponent("luqengine-mcp")
                try fm.copyItem(at: mcpExecutableURL, to: server)
                try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: server.path)
                if kind == .claude {
                    let manifest: [String: Any] = [
                        "manifest_version": "0.2",
                        "name": "lino-engine",
                        "display_name": "Lino Studio",
                        "version": "1.0.0",
                        "description": "Connect Claude Desktop to a selected Lino game project through the Lino MCP server.",
                        "author": ["name": "Lino"],
                        "server": [
                            "type": "binary",
                            "entry_point": "server/luqengine-mcp",
                            "mcp_config": [
                                "command": "${__dirname}/server/luqengine-mcp",
                                "args": [],
                                "env": ["LUQENGINE_WORKSPACE": "${user_config.project_directory}"]
                            ]
                        ],
                        "user_config": [
                            "project_directory": [
                                "type": "directory",
                                "title": "Lino project folder",
                                "description": "Choose the folder containing the project's project.lino file.",
                                "required": true,
                                "default": projectURL.path
                            ]
                        ]
                    ]
                    let data = try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys])
                    try data.write(to: staging.appendingPathComponent("manifest.json"), options: .atomic)
                    try """
                    # Lino for Claude Desktop

                    1. Open this .mcpb file with Claude Desktop.
                    2. Install the Lino Studio extension.
                    3. Set the project directory to the folder containing project.lino.
                    4. Open Claude's connectors and confirm Lino is connected.

                    The server provides full Lino app workflow control for the selected project. It can manage project files, scenes, objects, preview, builds, exports and editor navigation. Native Studio tools operate the active in-memory scene and viewport. It does not control unrelated macOS apps or inject arbitrary system-wide input.
                    """.write(to: staging.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)
                } else {
                    let escapedServer = server.path.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
                    let escapedProject = projectURL.path.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
                    let toml = """
                    [mcp_servers.lino]
                    command = "\(escapedServer)"
                    args = []
                    cwd = "\(escapedProject)"

                    [mcp_servers.lino.env]
                    LUQENGINE_WORKSPACE = "\(escapedProject)"
                    """
                    try toml.write(to: staging.appendingPathComponent("config.toml"), atomically: true, encoding: .utf8)
                    let config: [String: Any] = [
                        "mcpServers": [
                            "lino": [
                                "command": server.path,
                                "args": [],
                                "env": ["LUQENGINE_WORKSPACE": projectURL.path]
                            ]
                        ]
                    ]
                    let json = try JSONSerialization.data(withJSONObject: config, options: [.prettyPrinted, .sortedKeys])
                    try json.write(to: staging.appendingPathComponent("mcp-config.json"), options: .atomic)
                    try """
                    # Lino MCP for ChatGPT Desktop and Codex

                    This ZIP contains the Lino MCP executable and configuration examples for the selected project.

                    ## ChatGPT desktop
                    1. Extract this ZIP to a permanent folder.
                    2. Open ChatGPT Settings → MCP servers → Add server.
                    3. Choose a local STDIO server and use the executable path in mcp-config.json.
                    4. Set LUQENGINE_WORKSPACE to the project folder shown in the configuration.
                    5. Save and restart the MCP connection.

                    ## Codex
                    1. Copy the contents of config.toml into ~/.codex/config.toml, merging the [mcp_servers.lino] section if one already exists.
                    2. Keep the executable in this extracted folder, or update the command path after moving it.
                    3. Restart ChatGPT Desktop or Codex and check /mcp.

                    The MCP server can control Lino's supported desktop workflows for the configured project, including project files, scenes, objects, preview, build/export and editor navigation. Keep the Lino app open for app_control and Lino Studio open for live_studio commands.
                    """.write(to: staging.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)
                }
                try? fm.removeItem(at: output)
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
                process.arguments = ["-qr", output.path, "."]
                process.currentDirectoryURL = staging
                try process.run()
                process.waitUntilExit()
                guard process.terminationStatus == 0 else {
                    throw NSError(domain: "LinoAIHub", code: 1, userInfo: [NSLocalizedDescriptionKey: "Archive creation failed."])
                }
                DispatchQueue.main.async {
                    busy = false
                    status = "Created \(output.path)"
                    NSWorkspace.shared.activateFileViewerSelecting([output])
                }
            } catch {
                DispatchQueue.main.async {
                    busy = false
                    status = "Package creation failed: \(error.localizedDescription)"
                }
            }
        }
    }
}
