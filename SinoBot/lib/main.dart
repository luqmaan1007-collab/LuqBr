import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ai_router.dart';
import 'oauth_service.dart';
import 'mcp_client.dart';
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
      final token = await secure.read(key: 'mcp.token.${mcpServers[i].id}') ?? '';
      final s = mcpServers[i];
      mcpServers[i] = McpServerConfig(id: s.id, name: s.name, endpoint: s.endpoint, bearerToken: token);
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

  Future<void> send(String text, {SinoAgent? agent}) async {
    final a = agent ?? selected;
    if (a == null || text.trim().isEmpty || busy) return;
    messages.add(ChatLine(text.trim(), user: true));
    busy = true; status = 'Choosing the best available model…'; refresh();
    try {
      final r = await router.reply(prompt: text.trim(), agentName: a.name, instructions: a.instructions, ollamaEndpoint: ollama, geminiApiKey: geminiKey);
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
        final r = await router.reply(
          prompt: 'Team assignment: $task\nComplete your role and provide a concise result.',
          agentName: a.name, instructions: a.instructions, ollamaEndpoint: ollama, geminiApiKey: geminiKey);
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

  Widget pluginsPage() {
    final items = [
      ('Web research', 'Search public web information', Icons.travel_explore),
      ('Shopping', 'Product discovery and price comparison', Icons.shopping_bag_outlined),
      ('Gmail', 'Email search, drafts and sending', Icons.mail_outline),
      ('Google Calendar', 'Events and schedules', Icons.calendar_month_outlined),
      ('GitHub', 'Repositories, issues and pull requests', Icons.code),
      ('Files', 'Documents and local files', Icons.folder_open),
      ('Browser automation', 'Navigate sites and fill forms', Icons.language),
      ('MCP servers', 'Connect compatible tool servers', Icons.hub_outlined),
    ];
    return Column(children: [
      header('Plugin marketplace', 'Choose tools and permissions for your agents'),
      Expanded(child: ListView(padding: const EdgeInsets.all(15), children: [
        Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFF28223F), borderRadius: BorderRadius.circular(16)),
          child: const Text('This is the plugin catalogue and permission-selection foundation. Real account access requires provider OAuth/API setup. A toggle does not falsely mark an account as connected.', style: TextStyle(height: 1.4, color: Colors.white70))),
        const SizedBox(height: 8),
        ...items.map((p) => Card(child: SwitchListTile(
          value: plugins.contains(p.$1),
          onChanged: (v) async { if (v) { plugins.add(p.$1); } else { plugins.remove(p.$1); } await save(); refresh(); },
          secondary: CircleAvatar(backgroundColor: panel2, child: Icon(p.$3, color: accent)),
          title: Text(p.$1, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text(p.$2)))),
      ])),
    ]);
  }

  Widget settingsPage() => ListView(children: [
    header('Settings', 'AI providers, privacy and app preferences'),
    Card(child: ListTile(leading: const CircleAvatar(backgroundColor: panel2, child: Icon(Icons.memory, color: mint)),
      title: const Text('Ollama connection'), subtitle: Text(ollama.isEmpty ? 'Not connected · optional local/network model server' : ollama),
      trailing: const Icon(Icons.chevron_right), onTap: connectOllama)),
    FutureBuilder<List<String>>(future: router.ollamaModels(ollama), builder: (c, s) => Card(child: ListTile(
      leading: const Icon(Icons.model_training, color: accent), title: const Text('Available Ollama models'),
      subtitle: Text(s.hasData ? (s.data!.isEmpty ? 'No models found or server unavailable' : s.data!.join(', ')) : 'Checking connection…')))),
    const Card(child: ListTile(leading: Icon(Icons.auto_awesome, color: accent), title: Text('Automatic model selection'),
      subtitle: Text('Uses Gemini when configured, otherwise Ollama. It never silently upgrades to a paid API.'))),
    const Card(child: ListTile(leading: Icon(Icons.key_outlined, color: mint), title: Text('Gemini free tier'),
      subtitle: Text('Configured with GEMINI_API_KEY at build time. Free quota and model availability are controlled by Google. Never commit a real key to Git.'))),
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
