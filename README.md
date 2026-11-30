# LOD-AM analyses

Statistical analyses of the released data of [LOD-AM](https://lod-am.net) (Linked Open Data for
Ancient Metallurgy), in R. Every run is described in RDF (PROV-O) and becomes part of the LOD-AM
knowledge graph: which records it used, from which data release, with which code, methods and
software, and which results it produced. The model is in
[knowledge-graph `CONVENTIONS.md`](https://github.com/LOD-AM/knowledge-graph/blob/main/CONVENTIONS.md)
("Statistical analyses").

## How a run works
1. **The release is pinned** in `release.yml`: the version DOI of the website release on Zenodo and
   the sha256 of its manifest. The files are downloaded once into `data/` (not committed) and checked
   against the manifest on every run; a mismatch stops the run. It also names the release's
   `base_iri` (the IRIs its records carry; a run on it is named under the same base:
   `https://w3id.org/lod-am/id/run/<uuid>`, or `https://lod-am.net/id/run/<uuid>` for releases before the
   w3id switch, LOD-AM/planning#53) and `knowledge_graph`, the knowledge-graph commit whose rules apply to
   the release and its runs. When the release changes, the old block moves to `previous:` in the same file.
2. **An analysis** is a folder `analyses/<name>/`:
   - `analysis.yml`: label, description, the MaRDI methods it uses and the software (MaRDI ids)
   - `query.rq`: SPARQL 1.1 on the release; returns the analysed records as `?record`
   - `analysis.R`: defines `analyse(data, out_dir)`, writes its results into `out_dir` and returns
     `list(used_records = …, files = …)`. Only the records it really used count; records the code
     leaves out are documented by the query and the code, not in the record.
3. **A run** happens only for an analysis with `publish: true` in its `analysis.yml`, at a clean
   commit that is already pushed to this repository (`run.R` checks both):
   ```bash
   Rscript run.R <name> --dry-run     # try it out: results into a temporary folder, no record
   git push origin HEAD               # the code commit must be public first
   Rscript run.R <name>               # the real run: results/<name>/ and runs/<name>-<uuid>.ttl
   git add results/<name> runs/<name>-<uuid>.ttl
   git commit -m "Run <name> (<uuid>)"
   git tag run-<uuid> && git push origin HEAD run-<uuid>
   ```
   The record points to the code at the commit the run used, and to the results under the tag
   `run-<uuid>`. Merge pull requests with runs without squashing, so the tagged commit stays in `main`.
4. **A release** per published run, from its tag `run-<uuid>`: Zenodo archives it and mints a
   version DOI (LOD-AM/planning#54). Then link the run to it; the run record itself never changes:
   ```bash
   Rscript scripts/link_archive.R <uuid> <version DOI>   # writes runs/<name>-<uuid>.archive.ttl
   ```
   It checks with Zenodo that the DOI is the version DOI of release `run-<uuid>` (not the concept
   DOI), and links the run's result, code and query files to it with `dcterms:isPartOf`.

Copy `analyses/template/` for a new analysis (the template itself is never run).

## Drafts in the lab
Analyses are developed in the private repository `LOD-AM/analyses-lab`, a copy of this one (a
GitHub fork of a public repository would be public). There everything goes, `--dry-run` included.
An analysis that is meant for the knowledge graph comes here as a pull request with only its
folder (`analyses/<name>/`, plus helpers in `R/` it needs) and `publish: true`, so the lab's
history stays private. Real runs happen only here: `run.R` refuses a commit that is not on
`LOD-AM/analyses`, since the run record's code IRIs would not resolve.

## Setup
Once per machine, in a clone of this repository. Tested on Linux; the commands assume a shell.

1. **R 4.3.3**, the version in `renv.lock` and in CI. Another R works too, but `renv` warns and builds
   packages from source; for runs that match CI exactly, install 4.3.3 next to it, e.g. with
   [rig](https://github.com/r-lib/rig): `rig add 4.3.3`, then `rig default 4.3.3` (or run `Rscript` of that version).
2. **System libraries** some packages build against (Debian/Ubuntu):
   ```bash
   sudo apt-get install -y libuv1-dev libcurl4-openssl-dev
   ```
3. **R packages**, exactly as in `renv.lock`, into the project library (`.Rprofile` activates it; nothing
   goes into your user library):
   ```bash
   Rscript -e 'renv::restore(prompt = FALSE)'
   ```
   Without this step every script stops with "there is no package called …".
4. **Python 3 with rdflib**, pinned with hashes in `requirements.txt`, in a virtual environment. Queries run
   in Python rdflib (`scripts/sparql.py`), the same engine and version as the knowledge-graph's query tests,
   so a query behaves here exactly as there (full SPARQL 1.1, property paths included):
   ```bash
   python3 -m venv .venv && .venv/bin/pip install --require-hashes -r requirements.txt
   ```
   ```bash
   echo "LODAM_PYTHON=$PWD/.venv/bin/python" > .Renviron
   ```
   R reads `.Renviron` in the project folder at start, so `run.R` and the tests use that Python
   (default: `python3` on the `PATH`). The path must be absolute: the tests run in `tests/testthat/`.
   `.venv/` and `.Renviron` are not committed.
5. **`project.yml`**: the analyst's ORCID iD (the `prov:agent` of every run). Already set for the owner.
6. **Check it**: the unit tests, then a dry run of an analysis (results into a temporary folder, no record):
   ```bash
   Rscript tests/testthat.R
   ```
   ```bash
   Rscript run.R arslantepe-royal-tomb-palace-hoard --dry-run
   ```
   The dry run downloads the pinned release into `data/` (checked against its manifest) and ends with
   "dry run: 38 records used".

For `scripts/check_runs.sh` (see Checks) you also need a checkout of LOD-AM/knowledge-graph next to this one,
with `make install` and `make fetch` run there.

## Checks
- `Rscript tests/testthat.R`: unit tests (release check, queries, run records).
- `scripts/check_runs.sh <knowledge-graph checkout>`: every run record in `runs/` against the
  knowledge-graph's term checks and SHACL shapes, together with the release it names and the
  knowledge-graph vocabularies, so an analysed record that is not in the release is rejected. Each
  record is checked with the knowledge-graph commit pinned for its release (`knowledge_graph` in
  `release.yml`, checked out next to the given checkout as a git worktree): a published run stays valid
  when the rules move on.
- CI (`.github/workflows/check.yml`) runs both, plus an end-to-end run of the template on the
  release (never committed).

## Licence
Code: MIT ([LICENSE](LICENSE)). Results in `results/` and run records in `runs/`: CC BY 4.0
([LICENSE-results.md](LICENSE-results.md)).
