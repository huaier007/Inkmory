# Dictionary data

Upstream: https://github.com/skywind3000/ECDICT (MIT).

The browser bundles only the 100 entries used by this prototype, not the full
dictionary. `ecdict.js` records the upstream CSV Git blob SHA and import date.
`ECDICT-LICENSE.txt` preserves the upstream license and copyright notice.

Dictionary fields are retained verbatim. Phonetics are mainly British according
to the upstream README; switching British/American speech does not manufacture
separate IPA transcriptions.

Collocations, their Chinese glosses and bilingual example sentences are generated
learning content in `../word-cards.js` and `../collocations.js`. They are not
attributed to ECDICT and are not a comprehensive list of dictionary senses.
Synonyms and antonyms in `../word-tools.js` are also generated learning content,
grouped by a stated sense. Some senses intentionally have no direct antonym.
The direct HTML file preview uses the bundled 100-entry subset. The local server
uses the complete, verified 770,611-entry SQLite database and indexed base forms.
See `../START.md` to build and start it. The large generated database is ignored
by Git and is reproducible from the original CSV.

To rebuild from an upstream CSV already downloaded locally:

```sh
node prototype/sync-ecdict.cjs /path/to/ecdict.csv <official-git-blob-sha>
```

The importer checks the entire CSV against its official Git blob SHA before
extracting entries, and handles quoted commas, escaped quotes and multiline CSV.
Without a local CSV argument, the importer downloads via the GitHub API (subject
to that service's rate limits).
