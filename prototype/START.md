# ECDICT full dictionary preview

Requires Node.js 22.13 or later with `node:sqlite` (Node 26 is installed here).

From the repository root:

```powershell
node prototype/build-dictionary.cjs
node prototype/server.cjs
```

Open http://127.0.0.1:8765. The full CSV is validated against its upstream Git
blob SHA and imported into `prototype/data/dictionary.sqlite`. The generated
database is local and ignored by Git. To import a complete CSV already on disk,
pass its path to `build-dictionary.cjs` instead of downloading again.

The server binds only to localhost. Search uses prepared SQLite statements;
regular and irregular base forms come from ECDICT's `exchange` data. No invented
suffix-stripping rules are used. Lemmas that are identical to the queried entry
are omitted from the card. This is lemmatization, not etymological root analysis.

The original 100 example words retain their generated examples, collocations and
synonyms. Other dictionary entries display ECDICT definitions and inflections;
supplementary learning content is marked unavailable rather than fabricated.

Opening `index.html` directly is only the 100-word file preview. Use the local
HTTP URL for full dictionary queries.

Verify with:

```powershell
node prototype/smoke-test.cjs
node prototype/dictionary-test.cjs
```
