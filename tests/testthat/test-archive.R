rec <- function(doi = "10.5281/zenodo.2", concept = "10.5281/zenodo.1", version = "run-11111111-2222-4333-8444-555555555555")
  list(doi = doi, conceptdoi = concept, metadata = list(version = version))
id <- "11111111-2222-4333-8444-555555555555"

test_that("only the version DOI of this run's release is accepted", {
  expect_silent(check_archive_doi("10.5281/zenodo.2", id, rec()))
  expect_error(check_archive_doi("10.5281/zenodo.1", id, rec(doi = "10.5281/zenodo.2")), "not a Zenodo version DOI")
  expect_error(check_archive_doi("10.5281/zenodo.2", id, rec(concept = "10.5281/zenodo.2")), "concept DOI")
  expect_error(check_archive_doi("10.5281/zenodo.2", id, rec(version = "run-other")), "not run-")
})

test_that("the archive file links results, code and query, not the MaRDI plans, and is never overwritten", {
  analysis <- list(name = "template", label = "Test", description = NULL,
                   code = "analyses/template/analysis.R", query = "analyses/template/query.rq",
                   methods = "Q7271028", software = "Q56805")
  dir <- tempfile()
  write_run_record(analysis, "https://w3id.org/lod-am/id/analysis/00000000-0000-4000-8000-000000000001",
    c("results/template/a.csv", "results/template/b.csv"),
    release = list(version = "0.2.1", doi = "10.5281/zenodo.24469235", manifest_sha256 = strrep("a", 64),
                   base_iri = "https://w3id.org/lod-am/id/"),
    project = list(analyst = list(iri = "https://orcid.org/0000-0002-1825-0097", name = "T"), repository = "https://github.com/LOD-AM/analyses"),
    commit = strrep("1", 40), run_id = id, out_dir = dir)
  out <- write_archive_link(id, "https://doi.org/10.5281/zenodo.2", dir = dir, check = FALSE)
  q <- tempfile(fileext = ".rq")
  writeLines("PREFIX dcterms: <http://purl.org/dc/terms/> SELECT ?f ?a WHERE { ?f dcterms:isPartOf ?a }", q)
  res <- sparql(q, out)
  expect_equal(nrow(res), 4)                                   # 2 results, code, query
  expect_true(all(res$a == "https://doi.org/10.5281/zenodo.2"))
  expect_false(any(grepl("mardi", res$f)))
  expect_error(write_archive_link(id, "10.5281/zenodo.2", dir = dir, check = FALSE), "never changed")
  expect_error(write_archive_link(id, "10.1234/x", dir = dir, check = FALSE), "not a Zenodo DOI")
})
