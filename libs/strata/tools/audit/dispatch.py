"""Cross-check the closed opcode sets behind unreachable defensive switch arms.
This checks the current switch layout, not arbitrary C++ control flow.
"""
from pathlib import Path
import re

SRC = Path(__file__).resolve().parents[2] / "src"


def body(file, signature):
    source = (SRC / file).read_text()
    start = source.index("{", source.index(signature)) + 1
    return source[start:source.index("\n}", start)]


def cases(block):
    return set(re.findall(r"case Op::(\w+):", block))


def sent(block, function):
    # Labels that share one terminal dispatch may wrap across lines.
    groups = re.finditer(r"((?:case Op::\w+:\s*)+)([^;]*);", block)
    return {key for group in groups if re.search(r"\b" + function + r"\(", group[2])
            for key in cases(group[1])}


def tests(block):
    return set(re.findall(r"i.op == Op::(\w+)", block))


def same(owner, supplied, handled):
    if not supplied or supplied != handled:
        raise ValueError(f"{owner} dispatch changed: {sorted(supplied ^ handled)}")
    return len(supplied)


def verify():
    ops = {s.strip() for s in body("catalog/model.hpp", "enum class Op {").split(",")}
    step = body("runtime/step.cpp", "void Runtime::step(")
    evaluate = body("runtime/evaluate.cpp", "Number Runtime::evaluate(")
    binary = body("runtime/evaluate.cpp", "Number binary(")
    arithmetic = body("runtime/evaluate.cpp", "static Number compare_or_calculate(")
    context = body("runtime/context.cpp", "Number Runtime::inspect_context(")
    evidence = body("runtime/evaluate.cpp", "static Number work_evidence(")
    local = body("runtime/step.cpp", "static void local_step(")
    work = body("runtime/work.cpp", "void Runtime::work(")
    edit = body("runtime/work.cpp", "void Runtime::edit_work(")
    # Scalar equality continues into binary. Collection equality returns earlier.
    residual = ops - cases(step) - cases(evaluate) - (tests(arithmetic) - {"equal"})
    same("binary", residual, cases(binary))
    same("context", sent(evaluate, "inspect_context"), cases(context) | tests(context))
    same("work history", sent(evaluate, "work_evidence"), cases(evidence))
    same("local", sent(step, "local_step"), cases(local))
    # Handoff and retarget take an extra operand but still reach edit_work.
    consumed = tests(work) - {"handoff", "retarget"}
    same("work edit", sent(step, "work") - consumed, tests(edit))
    return len(ops)


if __name__ == "__main__":
    print(f"Checked five dispatch boundaries across {verify()} opcodes")
