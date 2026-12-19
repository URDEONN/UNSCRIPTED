"""Prueba de integración aislada en una copia temporal de los fuentes del proyecto."""
import base64
import datetime
import os
import shutil
import json
import tempfile
import time
from pathlib import Path

from mcp_client import Client, ROOT

def probar(client, folder):
    def call(name, **args):
        text = client.call(name, **args)
        print(name, text[:390], flush=True)
        return text

    client.initialize()
    started = running = False
    project = str(folder)
    try:
        call("get_version")
        call("launch_editor", project_path=project)
        started = True
        for _ in range(35):
            version = client.call("get_version")
            if "Live Editor Connected" in version and "4.8" in version:
                print(version[:260])
                break
            time.sleep(1)
        else:
            raise RuntimeError("Puente del editor no disponible")
        info = json.loads(call("get_project_info"))
        if Path(info["project_dir"]).resolve() != folder:
            raise RuntimeError("El puente conectado pertenece a otro proyecto")
        scene = "res://test_mcp.tscn"
        mesh = "res://cubo.tres"
        mat = "res://azul.tres"
        for intento in range(16):
            try:
                call("create_scene", scene_path=scene, root_type="Node3D", root_name="Prueba")
                break
            except RuntimeError as error:
                if "editor is still starting" not in str(error) or intento == 15:
                    raise
                time.sleep(1)
        call("get_open_scenes")
        for path, kind in [(mesh, "BoxMesh"), (mat, "StandardMaterial3D")]:
            call("create_resource", resource_path=path, class_name=kind)
        call("set_resource_properties", resource_path=mat, properties={"albedo_color": "#28b8ac"})
        call("add_node", node_type="MeshInstance3D", node_name="MCP_TEST", properties={"mesh": mesh})
        values = dict(position=[0.35, 0.1, 0], rotation_degrees=[16, 31, 0],
                      scale=[2, 1.5, 1], material_override=mat)
        call("set_node_properties", node_path="MCP_TEST", properties=values)
        call("add_node", node_type="Camera3D", node_name="Camara", properties={"position": [0, 0, 4]})
        call("add_node", node_type="DirectionalLight3D", node_name="Luz", properties={"rotation_degrees": [-37, 25, 0]})
        call("save_scene")
        call("get_node_properties", node_path="MCP_TEST", properties=list(values))
        assert "MCP_TEST" in call("get_scene_tree")
        saved = (folder / "test_mcp.tscn").read_text(encoding="utf8")
        assert all(x in saved for x in ["MCP_TEST", "azul.tres", "cubo.tres"])
        call("run_project", mode="process", scene=scene, project_path=project)
        running = True
        time.sleep(4)
        assert "MCP_TEST" in call("game_tree")
        output = json.loads(call("run_output"))
        if output["error_count"] or output["debugger_errors"]["error_count"]:
            raise RuntimeError("Errores durante la prueba MCP")
        result = client.request("tools/call", {"name": "godot_game_screenshot", "arguments": {}})
        for item in result["content"]:
            if item["type"] == "image":
                stamp = datetime.datetime.now().strftime("%Y%m%d_%H%M%S_%f")
                output = ROOT / "captures/diagnostics" / (stamp + "_MCP_TEST.png")
                with output.open("xb") as f:
                    f.write(base64.b64decode(item["data"]))
                print(output)
                break
        else:
            raise RuntimeError(str(result)[:400])
        print("MCP_TEST_OK")
    finally:
        try:
            if running:
                call("stop_project")
        finally:
            if started:
                call("close_editor", project_path=project, discard=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(dir=ROOT / ".local", prefix="MCP prueba ") as tmp:
        target = Path(tmp).resolve()
        for directory in ("addons/godot_mcp", "core/persistence", "rendering/camera",
                          "rendering/shaders", "scenes/diagnostics", "ui/debug"):
            shutil.copytree(ROOT / directory, target / directory)
        config = (ROOT / "project.godot").read_text(encoding="utf8")
        (target / "project.godot").write_text(config.replace(
            "res://scenes/main/rural.tscn", "res://scenes/diagnostics/diagnostico.tscn"
        ), encoding="utf8")
        os.chdir(target)
        client = Client(target)
        try:
            probar(client, target)
        finally:
            client.close()
            os.chdir(ROOT)
