import argparse
import sys
from .agent import LuqMindAgent
from .api import APIError
from .config import Config

HELP = """LuqMind Mini Terminal
/help                 Show commands
/status               Show runtime configuration
/remember <fact>      Save a user-approved permanent memory
/memory [search]      List saved memories
/forget <id>          Delete a saved memory
/clear-context        Clear this session's chat context
/exit                 Exit
Anything else         Send a message to the configured inference API
"""

def main(argv=None):
    parser = argparse.ArgumentParser(prog="luqmind", description="LuqMind V1 agent terminal")
    parser.add_argument("--version", action="version", version="LuqMind 1.0.0")
    parser.parse_args(argv)
    try:
        config = Config.from_env()
        agent = LuqMindAgent(config)
    except Exception as exc:
        print(f"LuqMind startup failed: {exc}", file=sys.stderr)
        raise SystemExit(2)
    print("LuqMind V1 Mini Terminal")
    print("Type /help for commands.")
    while True:
        try:
            line = input("luqmind> ").strip()
        except (EOFError, KeyboardInterrupt):
            print()
            break
        if not line:
            continue
        command, _, argument = line.partition(" ")
        command = command.lower()
        argument = argument.strip()
        try:
            if command == "/help":
                print(HELP)
            elif command == "/status":
                print("Version: 1.0.0")
                print(f"API configured: {'yes' if config.api_ready else 'no'}")
                print(f"Model: {config.model or 'not configured'}")
                print(f"Virtual address capacity: {agent.parameters.capacity:,}")
                print(f"Approved memories: {agent.memory.count()}")
                print(f"Memory database: {config.memory_path}")
            elif command == "/remember":
                if not argument:
                    print("Usage: /remember <fact>")
                else:
                    print(f"Saved memory {agent.remember(argument)}")
            elif command == "/memory":
                records = agent.memory.list(argument, limit=50)
                if not records:
                    print("No matching memories.")
                for item in records:
                    print(f"{item['id']}  {item['content']}")
            elif command == "/forget":
                if not argument:
                    print("Usage: /forget <id>")
                else:
                    confirmation = input(f"Delete memory {argument}? Type DELETE: ")
                    if confirmation == "DELETE":
                        print("Deleted." if agent.memory.delete(argument) else "Memory not found.")
                    else:
                        print("Cancelled.")
            elif command == "/clear-context":
                agent.clear_context()
                print("Session context cleared.")
            elif command in ("/exit", "/quit"):
                break
            elif command.startswith("/"):
                print("Unknown command. Type /help.")
            else:
                print(agent.ask(line))
        except APIError as exc:
            print(f"API error: {exc}")
        except (ValueError, OSError) as exc:
            print(f"Operation failed: {exc}")
    print("LuqMind closed.")

if __name__ == "__main__":
    main()
