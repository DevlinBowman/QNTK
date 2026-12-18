"""Walk LuaJIT source without reformatting it. Stop on unsupported syntax so
a new construct cannot silently disappear from the branch denominator."""

import re

TOKEN = re.compile(r"""
    (?P<skip>\s+|--\[(?P<c>=*)\[.*?\](?P=c)\]|--[^\n]*)
  | (?P<string>"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\[(?P<s>=*)\[.*?\](?P=s)\])
  | (?P<number>0[xX][\da-fA-F]+|(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?)
  | (?P<name>[a-zA-Z_]\w*)
  | (?P<symbol>\.\.\.|\.\.|[~=<>]=|.)
""", re.S | re.X)
PREC = {"or": 1, "and": 2, "==": 3, "~=": 3, "<": 3, "<=": 3, ">": 3, ">=": 3,
        "..": 4, "+": 5, "-": 5, "*": 6, "/": 6, "%": 6, "^": 8}
END = {"end", "until", "else", "elseif", ""}


class Grammar:
    def __init__(self, source):
        self.tokens = [t for t in TOKEN.finditer(source) if t.lastgroup != "skip"]
        self.index = 0

    def peek(self, ahead=0):
        i = self.index + ahead
        return self.tokens[i].group() if i < len(self.tokens) else ""

    def take(self, expected=None):
        token = self.peek()
        if not token or (expected and expected != token):
            raise ValueError(f"expected {expected or 'token'}, found {token!r}")
        self.index += 1
        return token

    def accept(self, text):
        if self.peek() != text:
            return False
        self.take()
        return True

    def arguments(self):
        if self.accept("("):
            if self.peek() != ")":
                self.values()
            self.take(")")
        elif self.peek() == "{":
            self.table()
        elif self.tokens[self.index].lastgroup == "string":
            self.take()
        else:
            raise ValueError("expected call arguments")

    def table(self):
        self.take("{")
        while not self.accept("}"):
            if self.accept("["):
                self.expression()
                self.take("]")
                self.take("=")
            elif self.peek(1) == "=":
                self.take()
                self.take("=")
            self.expression()
            if self.peek() != "}" and not (self.accept(",") or self.accept(";")):
                raise ValueError("expected field separator")

    def function(self):
        while not self.accept("("):
            self.take()
        while not self.accept(")"):
            self.take()
        self.block(None)
        self.take("end")

    def atom(self):
        if self.accept("function"):
            return self.function()
        if self.peek() == "{":
            return self.table()
        if self.peek() in {"-", "not", "#"}:
            self.take()
            return self.expression(7)
        if self.accept("("):
            self.expression()
            self.take(")")
        else:
            token = self.tokens[self.index]
            value = self.take()
            if token.lastgroup in {"number", "string"} or value in {"true","false","nil","..."}:
                return
            if token.lastgroup != "name" or value in END:
                raise ValueError(f"expected expression, found {value!r}")
        self.suffix()

    def suffix(self):
        while self.peek():
            if self.accept("["):
                self.expression()
                self.take("]")
            elif self.accept("."):
                self.take()
            elif self.accept(":"):
                self.take()
                self.arguments()
            elif self.peek() in {"(", "{"} or self.tokens[self.index].lastgroup == "string":
                self.arguments()
            else:
                return

    def expression(self, minimum=1):
        start = self.index
        self.atom()
        while PREC.get(self.peek(), 0) >= minimum:
            op = self.peek()
            if op in {"and","or"}:
                self.wrap(start, self.index, self.index)
            self.take()
            self.expression(PREC[op] + (op not in {"^", ".."}))

    def values(self):
        self.expression()
        while self.accept(","):
            self.expression()

    def conditional(self, keyword):
        start = self.index
        self.expression()
        self.wrap(start, self.index, keyword)

    def branch(self, loop):
        while True:
            self.conditional(self.index - 1)
            self.take("then")
            self.block(loop)
            if not self.accept("elseif"):
                break
        if self.accept("else"):
            self.block(loop)
        self.take("end")

    def block(self, loop):
        while self.peek() not in END:
            if self.accept(";"):
                continue
            if self.accept("if"):
                self.branch(loop)
            elif self.accept("while"):
                self.conditional(self.index - 1)
                self.take("do")
                self.block(None)
                self.take("end")
            elif self.accept("repeat"):
                self.block(None)
                self.take("until")
                self.conditional(self.index - 1)
            elif self.accept("for"):
                self.iteration(self.index - 1)
            elif self.accept("do"):
                self.block(loop)
                self.take("end")
            elif self.accept("break"):
                if loop is not None:
                    self.early_exit(loop)
            elif self.accept("return"):
                if self.peek() not in END and self.peek() != ";":
                    self.values()
            else:
                self.accept("local")
                if self.accept("function"):
                    self.function()
                else:
                    self.values()
                    if self.accept("="):
                        self.values()
