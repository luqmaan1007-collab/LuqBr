import 'package:flutter_test/flutter_test.dart';
import 'package:sino_bot/main.dart';

void main() {
  test('agent profile serializes and restores', () {
    final original = SinoAgent(
      id: 'test-agent',
      name: 'Test Agent',
      instructions: 'Be helpful',
      description: 'A test profile',
      emoji: '🤖',
      tools: ['MCP'],
    );
    final restored = SinoAgent.fromJson(original.toJson());
    expect(restored.id, original.id);
    expect(restored.name, original.name);
    expect(restored.instructions, original.instructions);
    expect(restored.tools, original.tools);
  });
}
