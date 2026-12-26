import sys

from luqmind.train import main

if __name__ == "__main__":
    arguments = list(sys.argv[1:])
    if "--output" in arguments:
        index = arguments.index("--output")
        arguments[index] = "--output-dir"
    sys.argv = [sys.argv[0], *arguments]
    main()
