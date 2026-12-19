"""Run a short-lived LuaLS session over stdio for editor contract tests."""
from contextlib import contextmanager
import json
import subprocess
from threading import Timer


class Client:
    def __init__(self, process):
        self.process = process
        self.sequence = 0

    def send(self, method, params, request=None):
        message = dict(jsonrpc="2.0", method=method, params=params)
        if request:
            message["id"] = request
        data = json.dumps(message).encode()
        self.process.stdin.write(f"Content-Length: {len(data)}\r\n\r\n".encode() + data)
        self.process.stdin.flush()

    def receive(self):
        headers = {}
        while True:
            line = self.process.stdout.readline()
            if not line:
                raise RuntimeError("LuaLS exited or exceeded the test timeout")
            if not line.strip():
                break
            key, value = line.split(b":", 1)
            headers[key.lower()] = value
        return json.loads(self.process.stdout.read(int(headers[b"content-length"])))

    def request(self, method, params):
        self.sequence += 1
        self.send(method, params, self.sequence)
        while True:
            packet = self.receive()
            if "method" not in packet and packet.get("id") == self.sequence:
                if "error" in packet:
                    raise RuntimeError(packet["error"])
                return packet["result"]

    def initialize(self, root):
        completion = {"completionItem": {"documentationFormat": ["markdown"],
                                         "resolveSupport": {"properties": ["documentation", "detail"]}}}
        self.request("initialize", dict(processId=None, rootUri=root.as_uri(),
                     workspaceFolders=[dict(uri=root.as_uri(), name=root.name)],
                     capabilities={"textDocument": {"completion": completion}}))
        self.send("initialized", {})
        self.send("workspace/didChangeConfiguration", {"settings": {"Lua": {
            "runtime": {"version": "LuaJIT"}, "workspace": {"checkThirdParty": False}}}})


@contextmanager
def session(binary, root):
    command = [binary, f"--logpath={root.parent / 'log'}", f"--metapath={root.parent / 'meta'}"]
    with subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE) as process:
        timeout = Timer(30, process.kill)
        timeout.start()
        try:
            client = Client(process)
            client.initialize(root)
            yield client
            client.request("shutdown", None)
            client.send("exit", None)
            process.wait(timeout=5)
        finally:
            timeout.cancel()
            if process.poll() is None:
                process.kill()
