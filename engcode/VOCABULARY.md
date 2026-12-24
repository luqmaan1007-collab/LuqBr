# ENGCODE vocabulary engine (v0.3)

ENGCODE accepts a growing set of English synonyms while keeping a small,
predictable executable grammar. The compiler normalizes statement-leading
synonyms before parsing. This means aliases use the same typed AST, IR,
interpreter, native C backend, and web pipeline as their canonical instruction.

Examples:

```eng
display "Hello!"
request "What is your name?"
say the answer

loop 3 times
    announce "Welcome!"
end loop

when the answer is yes
    speak "Great!"
else
    echo "Goodbye."
close if
```

The supported executable aliases are listed in `language/english-lexicon.txt`.
The normalizer never changes quoted text, comments, or unknown words. It only
normalizes the first word of a statement and recognized block phrases.

## How to expand toward 68,000 words

Do not make 68,000 words into 68,000 built-in opcodes. Keep the executable
instruction set small and map curated synonyms and grammatical forms onto it.
Add vocabulary by semantic category, record the part of speech and sense,
then add examples and parser/runtime tests. Words that are nouns, adjectives,
or ambiguous homonyms should only become meaningful in a defined context.

The current release expands the existing output, input, repetition, and
conditional instructions. It is not a 68,000-word dictionary yet. A complete
dictionary should be populated from a licensed lexical dataset rather than
invented or scraped without permission.
