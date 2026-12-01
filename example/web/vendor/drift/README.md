# drift web files

The two files drift opens SQLite with on the web, served with the app so
the web keeps the message cache too:

| File | What | From |
| --- | --- | --- |
| `sqlite3.wasm` | SQLite built to WebAssembly | the [sqlite3.dart](https://github.com/simolus3/sqlite3.dart) release `sqlite3-3.5.2` |
| `drift_worker.js` | drift's worker that owns the database (OPFS or IndexedDB) | the [drift](https://github.com/simolus3/drift) release `drift-2.34.0` |

Both are unchanged release assets under the MIT licence (`LICENSE`). Their
versions match the `sqlite3` and `drift` packages in the workspace's
`pubspec.lock`: a worker and a page of different versions do not talk.

They are produced by `tool/fetch_drift_web_assets.sh`, which pins both
versions and checksums. To update: change the versions in the script and
the checksums to the new release assets' (`shasum -a 256`), run it, commit
the files. The
example's `drift_web_assets_test` fails when a file is missing, differs
from its pin, or its pin no longer matches the lock file.
