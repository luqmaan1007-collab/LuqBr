from luqmind.assets import create_mesh_asset
from luqmind.mcp import list_tools
from luqmind.plugins import run_plugin

def test_procedural_polygon_generation_is_disabled(tmp_path, monkeypatch):
    import pytest
    from luqmind.assets import generate_polygon_mesh

    monkeypatch.setenv("LUQMIND_ASSET_DIR", str(tmp_path))
    with pytest.raises(RuntimeError, match="Procedural 3D generation is disabled"):
        generate_polygon_mesh("fantasy sword", preset="sword")
    assert list(tmp_path.iterdir()) == []

def test_plugins_are_opt_in(monkeypatch):
    monkeypatch.delenv("LUQMIND_ENABLE_LOCAL_PLUGINS", raising=False)
    assert "example_uppercase" not in {tool["name"] for tool in list_tools()["tools"]}
    monkeypatch.setenv("LUQMIND_ENABLE_LOCAL_PLUGINS", "1")
    assert "example_uppercase" in {tool["name"] for tool in list_tools()["tools"]}

def test_example_plugin_returns_structured_data(monkeypatch):
    monkeypatch.setenv("LUQMIND_ENABLE_LOCAL_PLUGINS", "1")
    result = run_plugin("example_uppercase", {"text": "hello luqmind"})
    assert result["text"] == "HELLO LUQMIND"
