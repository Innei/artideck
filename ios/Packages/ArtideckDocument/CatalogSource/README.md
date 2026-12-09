# Document node catalog

`Sources/ArtideckDocument/Catalog/node-catalog.json` is the Lexical state of `node-catalog.xml`, as Cloud serves it. `DocumentCatalogTests` fails when the renderer learns a node the catalog does not show.

To add a node:

1. Add a section for it to `node-catalog.xml`.
2. With the iOS QA environment up (`scripts/ios-qa/qa.ts up` in ryugi-cloud), copy the file and `assets/` to `/tmp/ios-qa/project/.artideck/artifacts/document/node-catalog/` and publish it with the QA hub's CLI.
3. Save `payload.state` from `GET /api/a/<id>` over `Catalog/node-catalog.json`, and copy `assets/` next to it.
