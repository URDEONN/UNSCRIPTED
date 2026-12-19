"""Cliente de diagnóstico stdio sin servicios ni dependencias externas."""
import json
import subprocess
import sys
import threading
from pathlib import Path
from queue import Queue, Empty

ROOT = Path(__file__).resolve().parents[1]
SERVER = ROOT / ".local/mcp-0.19.0/godot-mcp-x86_64-pc-windows-msvc.zip.files/godot-mcp.exe"


class Client:
    def __init__(self, cwd=ROOT):
        self.seq = 0
        self.queue = Queue()
        self.proc = subprocess.Popen([SERVER, "--feedback", "off"], cwd=cwd,
                                     stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        threading.Thread(target=self._read, daemon=True).start()

    def _read(self):
        for line in self.proc.stdout:
            self.queue.put(line)
        self.queue.put(None)

    def request(self, method, params, notify=False):
        packet = dict(jsonrpc="2.0", method=method, params=params)
        if not notify:
            self.seq += 1
            packet["id"] = self.seq
        self.proc.stdin.write((json.dumps(packet) + "\n").encode())
        self.proc.stdin.flush()
        if notify:
            return
        while True:
            try:
                line = self.queue.get(timeout=45)
            except Empty as exc:
                raise TimeoutError(method) from exc
            if not line:
                raise RuntimeError("Fin de stdio")
            message = json.loads(line)
            if message.get("id") == self.seq:
                if "error" in message:
                    raise RuntimeError(message["error"])
                return message["result"]

    def initialize(self):
        info = self.request("initialize", dict(protocolVersion="2025-06-18", capabilities={},
                            clientInfo=dict(name="unscripted", version="1.0")))
        self.request("notifications/initialized", {}, True)
        print("MCP", info["serverInfo"], flush=True)
        return self.request("tools/list", {})["tools"]

    def call(self, name, **kwargs):
        result = self.request("tools/call", {"name": "godot_" + name, "arguments": kwargs})
        content = "\n".join(c.get("text", "") for c in result["content"])
        if result.get("isError"):
            raise RuntimeError(name + " " + content[:1000])
        return content

    def close(self):
        self.proc.stdin.close()
        try:
            self.proc.wait(timeout=6)
        except subprocess.TimeoutExpired:
            self.proc.kill()
            self.proc.wait()


if __name__ == "__main__":
    client = Client()
    try:
        tools = client.initialize()
        if "--schemas" in sys.argv:
            (ROOT / ".local/schemas.json").write_text(json.dumps(tools), encoding="utf8")
        print(len(tools), "herramientas")
        print(client.call("get_version")[:500])
    finally:
        client.close()
