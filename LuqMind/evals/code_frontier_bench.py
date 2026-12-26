import argparse
import ast
import re
import signal
import sys

from luqmind.providers import stream_chat

TASKS = [
    {
        "name": "normalize_spaces",
        "prompt": "Write def normalize_spaces(text): that trims leading/trailing whitespace and replaces every run of whitespace with one ordinary space. Use only Python built-ins.",
        "tests": [(("  hello\n\tworld  ",), "hello world"), (("",), ""), (("a   b",), "a b")]
    },
    {
        "name": "is_palindrome",
        "prompt": "Write def is_palindrome(text): that checks a palindrome ignoring case, spaces and punctuation; only letters and digits count.",
        "tests": [(("A man, a plan, a canal: Panama!",), True), (("race a car",), False), (("!!!",), True)]
    },
    {
        "name": "merge_intervals",
        "prompt": "Write def merge_intervals(intervals): that sorts [start,end] pairs and merges overlapping or touching intervals. Return a list of two-item lists.",
        "tests": [(([[1,3],[2,6],[8,10],[10,12]],), [[1,6],[8,12]]), (([],), []), (([[5,7]],), [[5,7]])]
    },
    {
        "name": "word_frequencies",
        "prompt": "Write def word_frequencies(text): return a dictionary of lowercase word counts. Treat punctuation as separators and count Unicode words where practical. Use only Python built-ins.",
        "tests": [(("Red, red BLUE!",), {"red":2,"blue":1}), (("",), {})]
    },
    {
        "name": "flatten",
        "prompt": "Write def flatten(items): recursively flatten nested lists and tuples into one list, preserving order.",
        "tests": [(([1,[2,(3,)],4],), [1,2,3,4]), (([],), []), (([(1,2),[3]],), [1,2,3])]
    },
    {
        "name": "find_missing_number",
        "prompt": "Write def find_missing_number(numbers, n): numbers contains every integer from 1 through n except one. Return the missing integer in O(n) time.",
        "tests": [(([1,2,4,5],5), 3), (([2],2), 1), (([1,2],3), 3)]
    },
    {
        "name": "rotate_matrix",
        "prompt": "Write def rotate_matrix(matrix): return a new matrix rotated 90 degrees clockwise. Do not mutate the input.",
        "tests": [(([[1,2,3],[4,5,6]],), [[4,1],[5,2],[6,3]]), (([[1]],), [[1]]), (([],), [])]
    },
    {
        "name": "group_by",
        "prompt": "Write def group_by(items, key): group a list of dictionaries by the value at string key; return a dictionary mapping each value to a list of original dictionaries.",
        "tests": [(([{"kind":"a","n":1},{"kind":"b","n":2},{"kind":"a","n":3}], "kind"), {"a":[{"kind":"a","n":1},{"kind":"a","n":3}],"b":[{"kind":"b","n":2}]}), (([], "kind"), {})]
    },
    {
        "name": "parse_duration",
        "prompt": "Write def parse_duration(text): parse space-separated duration tokens such as '1h 2m 3s' and return total seconds. Support h, m, s and zero; reject unknown units with ValueError.",
        "tests": [(( "1h 2m 3s",), 3723), (( "90s",), 90), (( "2h",), 7200), (( "",), 0)]
    },
    {
        "name": "top_k_frequent",
        "prompt": "Write def top_k_frequent(values, k): return up to k values ordered by descending frequency; ties must keep the order of first appearance.",
        "tests": [(([1,1,2,2,2,3],2), [2,1]), ((["b","a","b","a","c"],2), ["b","a"]), (([1],0), [])]
    }
]

SAFE_BUILTINS = {
    "abs": abs, "all": all, "any": any, "bool": bool, "dict": dict, "enumerate": enumerate,
    "float": float, "int": int, "isinstance": isinstance, "len": len, "list": list,
    "max": max, "min": min, "range": range, "reversed": reversed, "round": round,
    "set": set, "sorted": sorted, "str": str, "sum": sum, "tuple": tuple, "zip": zip,
    "ValueError": ValueError, "TypeError": TypeError, "KeyError": KeyError
}

def extract_source(answer):
    match = re.search(r"```(?:python|py)?\s*(.*?)```", answer, re.I | re.S)
    return (match.group(1) if match else answer).strip()

def evaluate_source(task, source):
    try:
        tree = ast.parse(source)
        for node in ast.walk(tree):
            if isinstance(node, (ast.Import, ast.ImportFrom, ast.Global, ast.Nonlocal)):
                return False, "disallowed syntax"
            if isinstance(node, ast.Attribute) and node.attr.startswith("__"):
                return False, "dunder attribute access"
        namespace = {"__builtins__": SAFE_BUILTINS}
        exec(compile(tree, "<generated-solution>", "exec"), namespace, namespace)
        function = namespace.get(task["name"])
        if not callable(function):
            return False, "required function missing"
        for args, expected in task["tests"]:
            def timeout_handler(signum, frame):
                raise TimeoutError("solution exceeded the 2 second test limit")
            signal.signal(signal.SIGALRM, timeout_handler)
            signal.alarm(2)
            try:
                actual = function(*args)
            finally:
                signal.alarm(0)
            if actual != expected:
                return False, "test mismatch"
        return True, "passed"
    except Exception as exc:
        return False, type(exc).__name__ + ": " + str(exc)[:160]

def main():
    parser = argparse.ArgumentParser(description="LuqBot Code Frontier Bench (10 deterministic coding tasks)")
    parser.add_argument("--target", type=float, default=0.60)
    args = parser.parse_args()
    if not 0.0 <= args.target <= 1.0:
        raise SystemExit("--target must be between 0 and 1")
    results = []
    for index, task in enumerate(TASKS, 1):
        messages = [
            {"role": "system", "content": "You are a strong Python coding assistant. Return only one complete Python function definition, no prose and no markdown. Use only Python built-ins. Follow the exact function signature and requirements."},
            {"role": "user", "content": task["prompt"]}
        ]
        try:
            answer = "".join(stream_chat(messages, 900))
            passed, detail = evaluate_source(task, extract_source(answer))
        except Exception as exc:
            passed, detail = False, type(exc).__name__ + ": " + str(exc)[:160]
        results.append({"task": task["name"], "passed": passed, "detail": detail})
        print(("[%02d/10] " % index) + task["name"] + ": " + ("PASS" if passed else "FAIL") + " — " + detail, flush=True)
    score = sum(1 for item in results if item["passed"]) / len(TASKS)
    print("CODE_FRONTIER_BENCH_SCORE=%.2f%%" % (score * 100), flush=True)
    print("TARGET=%.2f%%" % (args.target * 100), flush=True)
    if score < args.target:
        print("FAIL: code benchmark score is below the required threshold.", flush=True)
        return 1
    print("PASS: code benchmark threshold met.", flush=True)
    return 0

if __name__ == "__main__":
    sys.exit(main())
