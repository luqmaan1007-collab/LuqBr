from luqmind.assets import create_mesh_asset
from luqmind.mcp import list_tools
from luqmind.plugins import run_plugin

def test_procedural_polygon_asset_exports_obj_and_zip(tmp_path, monkeypatch):
    monkeypatch.setenv("LUQMIND_ASSET_DIR", str(tmp_path))
    result = create_mesh_asset("test-sword", prompt="fantasy sword", preset="sword")
    assert result["vertex_count"] >= 8
    assert result["polygon_count"] >= 6
    assert result["download"].startswith("/v1/files/")
    assert (tmp_path / (result["id"] + ".zip")).is_file()

def test_plugins_are_opt_in(monkeypatch):
    monkeypatch.delenv("LUQMIND_ENABLE_LOCAL_PLUGINS", raising=False)
    assert "example_uppercase" not in {tool["name"] for tool in list_tools()["tools"]}
    monkeypatch.setenv("LUQMIND_ENABLE_LOCAL_PLUGINS", "1")
    assert "example_uppercase" in {tool["name"] for tool in list_tools()["tools"]}

def test_example_plugin_returns_structured_data(monkeypatch):
    monkeypatch.setenv("LUQMIND_ENABLE_LOCAL_PLUGINS", "1")
    result = run_plugin("example_uppercase", {"text": "hello luqmind"})
    assert result["text"] == "HELLO LUQMIND"
