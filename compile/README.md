# Elella

## Extras shared by all the books

- `make booklet-crops`: booklet with crop marks. `make cover`: outside cover for it, cut at all the marks; measure the pressed block and pass it: `make cover SPINE=15mm`. Settings: the top of `extras.mk`.
- Indents: `::: indent-4`, `::: right-indent-4`, `[]{.inline-indent-4}`. A quote inside a quote (`> > Who`) is its attribution and goes to the right.
- `make audio-text` (free) writes the text to be read aloud; `make audio` spends ElevenLabs credits, with the key in `elevenlabs/.env.local`.
- Release: pushing a new `version` (`metadata.yml`) to `main` builds and publishes the book on GitHub.
