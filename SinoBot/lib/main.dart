import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ai_router.dart';
import 'oauth_service.dart';
import 'mcp_client.dart';
import 'provider_tools.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';

const ink = Color(0xFF090B12);
const panel = Color(0xFF141927);
const panel2 = Color(0xFF1C2435);
const accent = Color(0xFF9B8CFF);
const mint = Color(0xFF76E4C1);

void main() => runApp(const SinoBotApp());

class SinoAgent {
  SinoAgent({required this.id, required this.name, required this.instructions, this.description = '', this.emoji = '🤖', this.tools = const []});
  final String id, name, instructions, description, emoji;
  final List<String> tools;
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'instructions': instructions, 'description': description, 'emoji': emoji, 'tools': tools};
  factory SinoAgent.fromJson(Map<String, dynamic> j) => SinoAgent(
    id: j['id'], name: j['name'], instructions: j['instructions'] ?? '',
    description: j['description'] ?? '', emoji: j['emoji'] ?? '🤖',
    tools: (j['tools'] as List<dynamic>? ?? []).cast<String>());
}

class ChatLine {
  ChatLine(this.text, {required this.user, this.source = ''});
  final String text;
  final bool user;
  final String source;
}

class SinoBotApp extends StatefulWidget {
  const SinoBotApp({super.key});
  @override
  State<SinoBotApp> createState() => _SinoBotAppState();
}

class _SinoBotAppState extends State<SinoBotApp> {
  final router = AiRouter();
  final oauth = SinoOAuth();
  final mcp = SinoMcpClient();
  final secure = FlutterSecureStorage();
  late final providerTools = SinoProviderTools(oauth);
  final mcpServers = <McpServerConfig>[];
  final mcpTools = <McpTool>[];
  String geminiKey = '';
  String stripeLink = '';
  final agents = <SinoAgent>[];
  final messages = <ChatLine>[];
  final plugins = <String>{};
  int tab = 0;
  String? selectedId;
  String ollama = '';
  String status = 'Ready';
  bool busy = false;

  SinoAgent? get selected {
    for (final agent in agents) {
      if (agent.id == selectedId) return agent;
    }
    return agents.isEmpty ? null : agents.first;
  }

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    try {
      final raw = p.getString('agents');
      if (raw != null) agents.addAll((jsonDecode(raw) as List).map((e) => SinoAgent.fromJson(e)));
    } catch (_) {}
    if (agents.isEmpty) {
      agents.addAll([
        SinoAgent(id: 'research', name: 'Research Agent', emoji: '🔎', description: 'Finds information and compares sources.', instructions: 'Research carefully. Separate verified facts from uncertainty.'),
        SinoAgent(id: 'builder', name: 'Builder Agent', emoji: '🛠️', description: 'Plans and builds apps, websites and code.', instructions: 'Act as a careful senior software engineer. Explain assumptions and provide useful code.'),
        SinoAgent(id: 'shopping', name: 'Shopping Agent', emoji: '🛍️', description: 'Compares products, prices and buying options.', instructions: 'Compare product suitability and total cost. Never claim to purchase anything without an approved checkout.'),
      ]);
    }
    selectedId ??= agents.first.id;
    plugins.addAll(p.getStringList('plugins') ?? []);
    ollama = p.getString('ollama') ?? '';
    try { mcpServers.addAll((jsonDecode(p.getString('mcp_servers') ?? '[]') as List).map((e) => McpServerConfig.fromJson(e))); } catch (_) {}
    geminiKey = await oauth.geminiKey() ?? '';
    stripeLink = await oauth.stripePaymentLink() ?? '';
    for (var i = 0; i < mcpServers.length; i++) {
      final token = mcpServers[i].oauthClientId.isNotEmpty
          ? (await oauth.mcpOAuthToken(mcpServers[i].id) ?? '')
          : (await secure.read(key: 'mcp.token.${mcpServers[i].id}') ?? '');
      final s = mcpServers[i];
      mcpServers[i] = McpServerConfig(id: s.id, name: s.name, endpoint: s.endpoint, bearerToken: token, oauthClientId: s.oauthClientId);
    }
    if (mounted) setState(() {});
    await save();
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('agents', jsonEncode(agents.map((a) => a.toJson()).toList()));
    await p.setStringList('plugins', plugins.toList());
    await p.setString('ollama', ollama);
    await p.setString('mcp_servers', jsonEncode(mcpServers.map((s) => s.toJson()).toList()));
  }

  void refresh() { if (mounted) setState(() {}); }


  Future<AiReply> executeAgentPrompt({required String prompt, required SinoAgent agent}) async {
    final availableTools = <McpTool>[...mcpTools];
    if (await oauth.connected('google')) {
      availableTools.addAll([
        const McpTool(serverId: 'google', name: 'gmail_search', description: 'Search Gmail messages by Gmail query.', inputSchema: {'type': 'object', 'properties': {'query': {'type': 'string'}}}),
        const McpTool(serverId: 'google', name: 'calendar_events', description: 'List upcoming Google Calendar events.', inputSchema: {'type': 'object', 'properties': {'limit': {'type': 'integer'}}}),
        const McpTool(serverId: 'google', name: 'gmail_send', description: 'Send an email using the connected Gmail account.', inputSchema: {'type': 'object', 'properties': {'to': {'type': 'string'}, 'subject': {'type': 'string'}, 'body': {'type': 'string'}}, 'required': ['to', 'subject', 'body']}),
      ]);
    }
    if (await oauth.connected('github')) {
      availableTools.addAll([
        const McpTool(serverId: 'github', name: 'github_repositories', description: 'List repositories available to the connected GitHub account.', inputSchema: {'type': 'object', 'properties': {}}),
        const McpTool(serverId: 'github', name: 'github_create_issue', description: 'Create a GitHub issue in a repository.', inputSchema: {'type': 'object', 'properties': {'repository': {'type': 'string'}, 'title': {'type': 'string'}, 'body': {'type': 'string'}}, 'required': ['repository', 'title']}),
      ]);
    }
    if (availableTools.isEmpty) {
      return router.reply(prompt: prompt, agentName: agent.name, instructions: agent.instructions,
        ollamaEndpoint: ollama, geminiApiKey: geminiKey);
    }
    final toolDescriptions = availableTools.map((t) => {
      'serverId': t.serverId, 'name': t.name, 'description': t.description, 'inputSchema': t.inputSchema,
    }).toList();
    var conversation = prompt;
    AiReply? lastReply;
    for (var round = 0; round < 4; round++) {
      final instruction = '''
You are an AI agent that can use connected MCP tools. Available tools:
${const JsonEncoder.withIndent('  ').convert(toolDescriptions)}
User task and previous tool results:
$conversation
Return ONLY valid JSON with this exact shape:
{"toolCalls":[{"serverId":"server id","name":"tool name","arguments":{}}],"answer":"short answer if no more tools are needed"}
Use an empty toolCalls array when finished. Do not invent tool names or server IDs. Never claim a tool succeeded unless its result is included. Request only the minimum permissions/actions needed.
''';
      lastReply = await router.reply(prompt: instruction, agentName: agent.name,
        instructions: agent.instructions, ollamaEndpoint: ollama, geminiApiKey: geminiKey);
      var raw = lastReply.text.trim();
      raw = raw.replaceFirst(RegExp(r'^\s*```(?:json)?\s*'), '').replaceFirst(RegExp(r'\s*```\s*$'), '');
      Map<String, dynamic>? plan;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) plan = decoded;
      } catch (_) {}
      if (plan == null || plan['toolCalls'] is! List) return lastReply;
      final calls = plan['toolCalls'] as List<dynamic>;
      if (calls.isEmpty) {
        final answer = plan['answer']?.toString().trim() ?? '';
        return AiReply(text: answer.isEmpty ? lastReply.text : answer,
          provider: lastReply.provider, model: lastReply.model);
      }
      final results = <String>[];
      for (final item in calls.take(3)) {
        if (item is! Map<String, dynamic>) continue;
        final serverId = item['serverId']?.toString() ?? '';
        final toolName = item['name']?.toString() ?? '';
        final arguments = item['arguments'] is Map<String, dynamic>
          ? item['arguments'] as Map<String, dynamic> : <String, dynamic>{};
        McpTool? selectedTool;
        for (final tool in availableTools) {
          if (tool.serverId == serverId && tool.name == toolName) { selectedTool = tool; break; }
        }
        McpServerConfig? selectedServer;
        for (final server in mcpServers) {
          if (server.id == serverId) { selectedServer = server; break; }
        }
        final toolForCall = selectedTool;
        final serverForCall = selectedServer;
        if (toolForCall == null || (serverForCall == null && serverId != 'google' && serverId != 'github')) {
          results.add('Tool $toolName was not available.'); continue;
        }
        final approved = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
          backgroundColor: panel, title: const Text('Agent requests a tool action'),
          content: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('${serverForCall?.name ?? serverId} · ${toolForCall.name}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(toolForCall.description),
            const SizedBox(height: 8),
            SelectableText(const JsonEncoder.withIndent('  ').convert(arguments)),
            const SizedBox(height: 8),
            const Text('This sends a real request to an external server. Approve only if you trust this server and these arguments.', style: TextStyle(color: Colors.white60, fontSize: 12)),
          ])),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Deny')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Approve'))]));
        if (approved != true) {
          results.add('Tool $toolName was denied by the user.');
          continue;
        }
        try {
          dynamic result;
          if (serverId == 'google' && toolName == 'gmail_search') {
            result = await providerTools.gmailMessages(query: arguments['query']?.toString() ?? 'in:anywhere');
          } else if (serverId == 'google' && toolName == 'calendar_events') {
            result = await providerTools.calendarEvents(limit: (arguments['limit'] as num?)?.toInt() ?? 10);
          } else if (serverId == 'google' && toolName == 'gmail_send') {
            result = await providerTools.sendGmail(to: arguments['to']?.toString() ?? '',
              subject: arguments['subject']?.toString() ?? '', body: arguments['body']?.toString() ?? '');
          } else if (serverId == 'github' && toolName == 'github_repositories') {
            result = await providerTools.githubRepositories();
          } else if (serverId == 'github' && toolName == 'github_create_issue') {
            result = await providerTools.createGitHubIssue(repository: arguments['repository']?.toString() ?? '',
              title: arguments['title']?.toString() ?? '', body: arguments['body']?.toString() ?? '');
          } else {
            result = await mcp.callTool(serverForCall!, toolName, arguments);
          }
          results.add('Tool $toolName result: ${const JsonEncoder.withIndent('  ').convert(result)}');
        } catch (e) {
          results.add('Tool $toolName failed: $e');
        }
      }
      conversation = '$prompt\n\nTool execution results:\n${results.join('\n\n')}\n\nContinue the task. Call another tool only if necessary; otherwise return the final answer in the required JSON format.';
    }
    return AiReply(text: 'Agent stopped after reaching the tool-call limit.\n\n$conversation',
      provider: lastReply?.provider ?? 'AI', model: lastReply?.model ?? 'unknown');
  }

  Future<void> send(String text, {SinoAgent? agent}) async {
    final a = agent ?? selected;
    if (a == null || text.trim().isEmpty || busy) return;
    messages.add(ChatLine(text.trim(), user: true));
    busy = true; status = 'Choosing the best available model…'; refresh();
    try {
      final r = await executeAgentPrompt(prompt: text.trim(), agent: a);
      messages.add(ChatLine(r.text, user: false, source: '${r.provider} · ${r.model}'));
      status = 'Answered by ${r.provider}';
    } catch (e) {
      messages.add(ChatLine('No AI provider could answer. $e', user: false, source: 'Provider connection'));
      status = 'Provider unavailable';
    } finally { busy = false; refresh(); }
  }

  Future<void> runTeam(String task) async {
    if (task.trim().isEmpty || busy || agents.isEmpty) return;
    messages.add(ChatLine('Team task: $task', user: true));
    busy = true; status = 'Agents are collaborating…'; refresh();
    final output = <String>[];
    try {
      for (final a in agents) {
        status = '${a.name} is working…'; refresh();
        final prior = output.isEmpty ? 'No other agent has contributed yet.' : output.join('\n\n');
        final r = await executeAgentPrompt(
          prompt: 'Team assignment: $task\n\nPrior team contributions:\n$prior\n\nBuild on the earlier work and complete your assigned role.',
          agent: a);
        output.add('## ${a.emoji} ${a.name}\n${r.text}\n\n${r.provider} · ${r.model}');
      }
      messages.add(ChatLine(output.join('\n\n---\n\n'), user: false, source: 'Team run · sequential delegation'));
      status = 'Team task completed';
    } catch (e) {
      messages.add(ChatLine('Team run stopped: $e', user: false, source: 'Team run'));
      status = 'Team task interrupted';
    } finally { busy = false; refresh(); }
  }

  Future<void> createAgent() async {
    final name = TextEditingController(), emoji = TextEditingController(text: '🤖');
    final desc = TextEditingController(), instructions = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      backgroundColor: panel, title: const Text('Create an agent'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Agent name')),
        TextField(controller: emoji, decoration: const InputDecoration(labelText: 'Avatar emoji')),
        TextField(controller: desc, decoration: const InputDecoration(labelText: 'Description')),
        TextField(controller: instructions, minLines: 3, maxLines: 5, decoration: const InputDecoration(labelText: 'Personality and instructions')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Create'))]));
    if (ok == true && name.text.trim().isNotEmpty) {
      final id = DateTime.now().microsecondsSinceEpoch.toString();
      agents.add(SinoAgent(id: id, name: name.text.trim(), emoji: emoji.text.trim().isEmpty ? '🤖' : emoji.text.trim(), description: desc.text.trim(), instructions: instructions.text.trim()));
      selectedId = id; await save(); refresh();
    }
    name.dispose(); emoji.dispose(); desc.dispose(); instructions.dispose();
  }

  Future<void> connectOllama() async {
    final c = TextEditingController(text: ollama);
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: panel, title: const Text('Connect Ollama'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Enter an Ollama server address reachable from this phone. Sino Bot does not install or host Ollama.'),
        const SizedBox(height: 12),
        TextField(controller: c, keyboardType: TextInputType.url, decoration: const InputDecoration(hintText: 'http://192.168.1.20:11434')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save'))]));
    if (ok == true) { ollama = c.text.trim(); await save(); refresh(); }
    c.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Sino Bot', debugShowCheckedModeBanner: false,
    theme: ThemeData(brightness: Brightness.dark, scaffoldBackgroundColor: ink,
      colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.dark),
      useMaterial3: true,
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: panel2, border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none))),
    home: Scaffold(
      body: SafeArea(child: IndexedStack(index: tab, children: [chatPage(), agentsPage(), pluginsPage(), settingsPage()])),
      bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (v) => setState(() => tab = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Chat'),
          NavigationDestination(icon: Icon(Icons.smart_toy_outlined), selectedIcon: Icon(Icons.smart_toy), label: 'Agents'),
          NavigationDestination(icon: Icon(Icons.extension_outlined), selectedIcon: Icon(Icons.extension), label: 'Plugins'),
          NavigationDestination(icon: Icon(Icons.tune), label: 'Settings'),
        ]),
    ));

  Widget header(String title, String subtitle, {Widget? action}) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
    child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -0.8)),
      Text(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 12)),
    ])), if (action != null) action]));

  Widget chatPage() => Column(children: [
    header('Sino Bot', 'Your AI team, one conversation', action: IconButton(onPressed: createAgent, icon: const Icon(Icons.add_circle_outline))),
    SizedBox(height: 46, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14),
      children: agents.map((a) => Padding(padding: const EdgeInsets.only(right: 7), child: ChoiceChip(
        selected: selectedId == a.id, label: Text('${a.emoji} ${a.name}'),
        onSelected: (_) => setState(() { selectedId = a.id; messages.clear(); })))).toList())),
    Expanded(child: messages.isEmpty
      ? Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 76, height: 76, decoration: BoxDecoration(gradient: const LinearGradient(colors: [accent, mint]), borderRadius: BorderRadius.circular(25)),
            child: const Icon(Icons.auto_awesome, color: ink, size: 38)),
          const SizedBox(height: 18),
          const Text('What should your agents do?', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(selected == null ? 'Create your first agent.' : 'Chat with ${selected!.name}, or delegate a task to your team.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60)),
          const SizedBox(height: 18),
          Wrap(spacing: 8, children: ['Plan a project', 'Compare products', 'Build an app'].map((s) => ActionChip(label: Text(s), onPressed: () => send(s))).toList()),
        ])))
      : ListView.builder(padding: const EdgeInsets.all(14), itemCount: messages.length + (busy ? 1 : 0), itemBuilder: (c, i) {
          if (i == messages.length) return const Padding(padding: EdgeInsets.all(16), child: Row(children: [SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)), SizedBox(width: 10), Text('Agents are thinking…')]));
          final m = messages[i];
          return Align(alignment: m.user ? Alignment.centerRight : Alignment.centerLeft, child: Container(
            constraints: const BoxConstraints(maxWidth: 680), margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: m.user ? const Color(0xFF39325E) : panel, borderRadius: BorderRadius.circular(17)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SelectableText(m.text, style: const TextStyle(height: 1.45)),
              if (m.source.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(m.source, style: const TextStyle(fontSize: 10, color: Colors.white38))),
            ])));
        })),
    Padding(padding: const EdgeInsets.fromLTRB(14, 5, 14, 12), child: Column(children: [
      Row(children: [Expanded(child: Text(status, style: const TextStyle(color: Colors.white38, fontSize: 11))),
        TextButton.icon(onPressed: busy ? null : teamDialog, icon: const Icon(Icons.groups_2_outlined, size: 17), label: const Text('Run team'))]),
      Composer(enabled: !busy, onSend: send),
    ])),
  ]);

  Future<void> teamDialog() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: panel, title: const Text('Give your team a task'),
      content: TextField(controller: c, minLines: 2, maxLines: 5, decoration: const InputDecoration(hintText: 'Research products, compare prices and prepare a buying checklist…')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Start task'))]));
    if (ok == true) runTeam(c.text);
    c.dispose();
  }

  Widget agentsPage() => Column(children: [
    header('Your agents', '${agents.length} personal agents', action: FilledButton.icon(onPressed: createAgent, icon: const Icon(Icons.add), label: const Text('Create'))),
    Expanded(child: ListView(padding: const EdgeInsets.all(15), children: [
      Container(padding: const EdgeInsets.all(17), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF292344), Color(0xFF172B36)]), borderRadius: BorderRadius.circular(20)),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.hub_outlined, color: mint, size: 30), SizedBox(height: 10),
          Text('Build your own AI team', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          SizedBox(height: 5), Text('Create agents with their own roles, instructions and approved tools. Model selection is automatic.', style: TextStyle(color: Colors.white70, height: 1.4)),
        ])),
      const SizedBox(height: 10),
      ...agents.map((a) => Card(child: ListTile(contentPadding: const EdgeInsets.all(12),
        leading: CircleAvatar(radius: 24, backgroundColor: panel2, child: Text(a.emoji, style: const TextStyle(fontSize: 23))),
        title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(a.description.isEmpty ? a.instructions : a.description, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: PopupMenuButton<String>(onSelected: (v) async {
          if (v == 'chat') { selectedId = a.id; messages.clear(); setState(() => tab = 0); }
          if (v == 'delete' && agents.length > 1) { agents.removeWhere((x) => x.id == a.id); if (selectedId == a.id) selectedId = agents.first.id; await save(); refresh(); }
        }, itemBuilder: (_) => const [PopupMenuItem(value: 'chat', child: Text('Chat with agent')), PopupMenuItem(value: 'delete', child: Text('Delete agent'))]),
        onTap: () { selectedId = a.id; setState(() => tab = 0); }))),
    ])),
  ]);

  Future<void> connectAccount(String provider) async {
    try {
      final ok = provider == 'google' ? await oauth.connectGoogle() : await oauth.connectGitHub();
      if (ok && mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${provider == 'google' ? 'Google' : 'GitHub'} connected securely.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Connection failed: $e')));
    }
  }

  Future<void> addMcpServer() async {
    final name = TextEditingController();
    final endpoint = TextEditingController();
    final token = TextEditingController();
    final oauthId = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: panel, title: const Text('Add MCP server'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Server name')),
        TextField(controller: endpoint, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'HTTPS endpoint', hintText: 'https://example.com/mcp')),
        TextField(controller: token, obscureText: true, decoration: const InputDecoration(labelText: 'Bearer token (optional)')),
        TextField(controller: oauthId, decoration: const InputDecoration(labelText: 'OAuth client ID (optional)', helperText: 'Use this for MCP OAuth 2.1 / PKCE instead of a bearer token.')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Connect'))]));
    if (ok == true) {
      final uri = Uri.tryParse(endpoint.text.trim());
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('MCP servers must use a valid HTTPS URL.')));
      } else {
        final id = DateTime.now().microsecondsSinceEpoch.toString();
        var accessToken = token.text.trim();
        try {
          if (oauthId.text.trim().isNotEmpty) {
            accessToken = await oauth.connectMcpOAuth(serverId: id, resourceUri: uri, clientId: oauthId.text.trim());
          }
          final server = McpServerConfig(id: id, name: name.text.trim().isEmpty ? uri.host : name.text.trim(), endpoint: uri.toString(), bearerToken: accessToken, oauthClientId: oauthId.text.trim());
          final tools = await mcp.connectAndListTools(server);
          mcpServers.add(server);
          mcpTools.addAll(tools);
          if (server.bearerToken.isNotEmpty && server.oauthClientId.isEmpty) await secure.write(key: 'mcp.token.$id', value: server.bearerToken);
          await save();
          if (mounted) {
            setState(() {});
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Connected ${server.name}: ${tools.length} tools discovered.')));
          }
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('MCP connection failed: $e')));
        }
      }
    }
    name.dispose(); endpoint.dispose(); token.dispose(); oauthId.dispose();
  }

  Future<void> invokeMcpTool(McpTool tool) async {
    McpServerConfig? server;
    for (final item in mcpServers) { if (item.id == tool.serverId) { server = item; break; } }
    if (server == null) return;
    final args = TextEditingController(text: '{}');
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: panel, title: Text('Run ${tool.name}'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tool.description),
        const SizedBox(height: 10),
        TextField(controller: args, minLines: 3, maxLines: 8, decoration: const InputDecoration(labelText: 'JSON arguments')),
        const SizedBox(height: 8),
        const Text('This sends a request to the connected MCP server. Review the arguments before running.', style: TextStyle(color: Colors.white60, fontSize: 12)),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Approve and run'))]));
    if (ok == true) {
      try {
        final decoded = jsonDecode(args.text);
        if (decoded is! Map<String, dynamic>) throw const FormatException('Arguments must be a JSON object.');
        final result = await mcp.callTool(server, tool.name, decoded);
        if (mounted) showDialog<void>(context: context, builder: (ctx) => AlertDialog(
          backgroundColor: panel, title: Text('${tool.name} result'),
          content: SingleChildScrollView(child: SelectableText(const JsonEncoder.withIndent('  ').convert(result))),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))]));
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Tool failed: $e')));
      }
    }
    args.dispose();
  }

  Future<void> configureGeminiKey() async {
    final input = TextEditingController(text: geminiKey);
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: panel, title: const Text('Gemini API key'),
      content: TextField(controller: input, obscureText: true, decoration: const InputDecoration(hintText: 'Paste your Google AI Studio API key')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save securely'))]));
    if (ok == true) {
      geminiKey = input.text.trim();
      await oauth.saveGeminiKey(geminiKey);
      if (mounted) setState(() {});
    }
    input.dispose();
  }

  Future<void> configureStripeLink() async {
    final input = TextEditingController(text: stripeLink);
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: panel, title: const Text('Stripe Payment Link'),
      content: TextField(controller: input, keyboardType: TextInputType.url, decoration: const InputDecoration(hintText: 'https://buy.stripe.com/...')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save'))]));
    if (ok == true) {
      final uri = Uri.tryParse(input.text.trim());
      if (uri != null && uri.scheme == 'https' && (uri.host == 'buy.stripe.com' || uri.host == 'checkout.stripe.com')) {
        stripeLink = uri.toString();
        await oauth.saveStripePaymentLink(stripeLink);
        if (mounted) setState(() {});
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a valid Stripe Payment Link from your Stripe Dashboard.')));
      }
    }
    input.dispose();
  }

  Future<void> openStripeCheckout() async {
    final uri = Uri.tryParse(stripeLink);
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open Stripe Checkout.')));
    }
  }


  Future<void> showProviderResult(String title, Future<dynamic> Function() action) async {
    try {
      final result = await action();
      if (!mounted) return;
      showDialog<void>(context: context, builder: (ctx) => AlertDialog(
        backgroundColor: panel, title: Text(title),
        content: SingleChildScrollView(child: SelectableText(const JsonEncoder.withIndent('  ').convert(result))),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))]));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$title failed: $e')));
    }
  }

  Future<void> sendEmailDialog() async {
    final to = TextEditingController(), subject = TextEditingController(), body = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: panel, title: const Text('Send Gmail message'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: to, decoration: const InputDecoration(labelText: 'Recipient email')),
        TextField(controller: subject, decoration: const InputDecoration(labelText: 'Subject')),
        TextField(controller: body, minLines: 3, maxLines: 6, decoration: const InputDecoration(labelText: 'Message')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Review send'))]));
    if (ok == true && mounted) {
      final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        backgroundColor: panel, title: const Text('Confirm sending'),
        content: Text('Send this email to ${to.text.trim()}? This will send a real email from your Google account.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send email'))]));
      if (confirm == true) {
        await showProviderResult('Gmail send result', () => providerTools.sendGmail(to: to.text.trim(), subject: subject.text.trim(), body: body.text.trim()));
      }
    }
    to.dispose(); subject.dispose(); body.dispose();
  }

  Future<void> createIssueDialog() async {
    final repo = TextEditingController(), title = TextEditingController(), body = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: panel, title: const Text('Create GitHub issue'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: repo, decoration: const InputDecoration(labelText: 'Repository', hintText: 'owner/repository')),
        TextField(controller: title, decoration: const InputDecoration(labelText: 'Issue title')),
        TextField(controller: body, minLines: 3, maxLines: 6, decoration: const InputDecoration(labelText: 'Issue description')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Review issue'))]));
    if (ok == true && mounted) {
      final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        backgroundColor: panel, title: const Text('Confirm GitHub issue'),
        content: Text('Create a real issue in ${repo.text.trim()}?'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create issue'))]));
      if (confirm == true) {
        await showProviderResult('GitHub issue result', () => providerTools.createGitHubIssue(repository: repo.text.trim(), title: title.text.trim(), body: body.text.trim()));
      }
    }
    repo.dispose(); title.dispose(); body.dispose();
  }

  Widget pluginsPage() => Column(children: [
    header('Connections & tools', 'Real OAuth accounts and MCP tool servers', action: IconButton(onPressed: addMcpServer, icon: const Icon(Icons.add_link))),
    Expanded(child: ListView(padding: const EdgeInsets.all(15), children: [
      Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFF28223F), borderRadius: BorderRadius.circular(16)),
        child: const Text('Connect accounts to authorize Sino Bot. OAuth tokens are stored in the device secure storage. Review every tool call before running it.', style: TextStyle(height: 1.4, color: Colors.white70))),
      const SizedBox(height: 10),
      Card(child: ListTile(leading: const Icon(Icons.g_mobiledata, size: 32, color: mint), title: const Text('Google / Gmail / Calendar'),
        subtitle: Text(SinoOAuth.googleClientId.isEmpty ? 'OAuth client ID not configured' : 'Client configured · consent required'),
        trailing: FilledButton(onPressed: SinoOAuth.googleClientId.isEmpty ? null : () => connectAccount('google'), child: const Text('Connect')))),
      Card(child: ListTile(leading: const Icon(Icons.code, color: accent), title: const Text('GitHub'),
        subtitle: Text(SinoOAuth.githubClientId.isEmpty ? 'OAuth App client ID not configured' : 'Client configured · consent required'),
        trailing: FilledButton(onPressed: SinoOAuth.githubClientId.isEmpty ? null : () => connectAccount('github'), child: const Text('Connect')))),
      Wrap(spacing: 8, runSpacing: 4, children: [
        OutlinedButton.icon(onPressed: () => showProviderResult('Gmail messages', () => providerTools.gmailMessages()),
          icon: const Icon(Icons.inbox_outlined), label: const Text('Read Gmail')),
        OutlinedButton.icon(onPressed: () => showProviderResult('Upcoming calendar events', () => providerTools.calendarEvents()),
          icon: const Icon(Icons.event), label: const Text('Calendar')),
        OutlinedButton.icon(onPressed: sendEmailDialog, icon: const Icon(Icons.send_outlined), label: const Text('Send email')),
        OutlinedButton.icon(onPressed: () => showProviderResult('GitHub repositories', () => providerTools.githubRepositories()),
          icon: const Icon(Icons.folder_open), label: const Text('List repos')),
        OutlinedButton.icon(onPressed: createIssueDialog, icon: const Icon(Icons.add_task), label: const Text('Create issue')),
      ]),
      const SizedBox(height: 12),
      Row(children: [const Expanded(child: Text('MCP servers', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
        TextButton.icon(onPressed: addMcpServer, icon: const Icon(Icons.add), label: const Text('Add server'))]),
      if (mcpServers.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No MCP servers connected. Add a Streamable HTTP MCP endpoint.'))),
      ...mcpServers.map((s) => Card(child: ListTile(
        leading: const CircleAvatar(backgroundColor: panel2, child: Icon(Icons.hub_outlined, color: mint)),
        title: Text(s.name), subtitle: Text(s.endpoint, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async {
          await mcp.disconnect(s);
          mcpServers.removeWhere((x) => x.id == s.id);
          mcpTools.removeWhere((x) => x.serverId == s.id);
          await secure.delete(key: 'mcp.token.${s.id}');
          await oauth.disconnectMcpOAuth(s.id);
          await save(); if (mounted) setState(() {});
        })))),
      if (mcpTools.isNotEmpty) ...[
        const SizedBox(height: 10),
        const Text('Discovered tools', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ...mcpTools.map((t) => Card(child: ListTile(
          leading: const Icon(Icons.build_circle_outlined, color: accent),
          title: Text(t.name), subtitle: Text(t.description, maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: IconButton(icon: const Icon(Icons.play_arrow), onPressed: () => invokeMcpTool(t))))),
      ],
      const SizedBox(height: 12),
      Card(child: ListTile(leading: const Icon(Icons.shopping_bag_outlined, color: mint),
        title: const Text('Stripe Checkout'),
        subtitle: Text(stripeLink.isEmpty ? 'Add your Stripe Payment Link in Settings' : 'Payment Link configured'),
        trailing: FilledButton(onPressed: stripeLink.isEmpty ? configureStripeLink : openStripeCheckout,
          child: Text(stripeLink.isEmpty ? 'Set up' : 'Checkout')))),
    ])),
  ]);

    Widget settingsPage() => ListView(children: [
    header('Settings', 'AI providers, privacy and app preferences'),
    Card(child: ListTile(
      leading: const Icon(Icons.auto_awesome, color: accent),
      title: const Text('Gemini API key'),
      subtitle: Text(geminiKey.isEmpty ? 'Not configured · add your own free-tier API key' : 'Saved securely on this device'),
      trailing: TextButton(onPressed: configureGeminiKey, child: Text(geminiKey.isEmpty ? 'Add key' : 'Change')),
    )),
    Card(child: ListTile(
      leading: const Icon(Icons.credit_card, color: mint),
      title: const Text('Stripe Payment Link'),
      subtitle: Text(stripeLink.isEmpty ? 'Not configured' : 'Saved securely on this device'),
      trailing: TextButton(onPressed: configureStripeLink, child: Text(stripeLink.isEmpty ? 'Set up' : 'Change')),
    )),
    Card(child: ListTile(leading: const CircleAvatar(backgroundColor: panel2, child: Icon(Icons.memory, color: mint)),
      title: const Text('Ollama connection'), subtitle: Text(ollama.isEmpty ? 'Not connected · optional local/network model server' : ollama),
      trailing: const Icon(Icons.chevron_right), onTap: connectOllama)),
    FutureBuilder<List<String>>(future: router.ollamaModels(ollama), builder: (c, s) => Card(child: ListTile(
      leading: const Icon(Icons.model_training, color: accent), title: const Text('Available Ollama models'),
      subtitle: Text(s.hasData ? (s.data!.isEmpty ? 'No models found or server unavailable' : s.data!.join(', ')) : 'Checking connection…')))),
    const Card(child: ListTile(leading: Icon(Icons.auto_awesome, color: accent), title: Text('Automatic model selection'),
      subtitle: Text('Uses your Gemini key when saved, otherwise Ollama. Sino Bot never silently switches to a paid provider.'))),
    const Card(child: ListTile(leading: Icon(Icons.key_outlined, color: mint), title: Text('Gemini free tier'),
      subtitle: Text('Your personal API key is encrypted in device secure storage. Google controls free quotas and model access.'))),
    const Card(child: ListTile(leading: Icon(Icons.privacy_tip_outlined), title: Text('Local data'),
      subtitle: Text('Agent profiles, plugin toggles and Ollama address are stored on this device. Chat is currently kept in memory for the session.'))),
    const Card(child: ListTile(leading: Icon(Icons.shield_outlined), title: Text('Sensitive actions'),
      subtitle: Text('Purchases, payments, outbound messages and destructive actions must require explicit user confirmation and real provider authorization.'))),
    Padding(padding: const EdgeInsets.all(16), child: OutlinedButton.icon(onPressed: () => showAboutDialog(context: context, applicationName: 'Sino Bot', applicationVersion: '1.0.0'),
      icon: const Icon(Icons.info_outline), label: const Text('About Sino Bot'))),
  ]);
}

class Composer extends StatefulWidget {
  const Composer({super.key, required this.enabled, required this.onSend});
  final bool enabled;
  final Future<void> Function(String) onSend;
  @override
  State<Composer> createState() => _ComposerState();
}
class _ComposerState extends State<Composer> {
  final c = TextEditingController();
  @override
  void dispose() { c.dispose(); super.dispose(); }
  void submit() { final text = c.text.trim(); if (text.isEmpty || !widget.enabled) return; c.clear(); widget.onSend(text); }
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
    Expanded(child: TextField(controller: c, minLines: 1, maxLines: 5, enabled: widget.enabled, onSubmitted: (_) => submit(),
      decoration: const InputDecoration(hintText: 'Message Sino Bot…', contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14)))),
    const SizedBox(width: 8),
    IconButton.filled(onPressed: widget.enabled ? submit : null, style: IconButton.styleFrom(backgroundColor: accent, foregroundColor: ink, minimumSize: const Size(50, 50)), icon: const Icon(Icons.arrow_upward)),
  ]);
}
