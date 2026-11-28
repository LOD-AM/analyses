# Link the files of a published run to its Zenodo archive (knowledge-graph CONVENTIONS.md
# "Statistical analyses", LOD-AM/planning#54): after the GitHub release of tag run-<uuid> and
# Zenodo's version DOI, write runs/<name>-<uuid>.archive.ttl. The run record itself never changes.

zenodo_record <- function(doi) {
  id <- sub("^10[.]5281/zenodo[.]", "", doi)
  url <- paste0("https://zenodo.org/api/records/", id)
  jsonlite::fromJSON(url, simplifyVector = FALSE)
}

# The DOI must be the version DOI of exactly this run's release, never the concept DOI.
check_archive_doi <- function(doi, run_id, record = zenodo_record(doi)) {
  if (!identical(record$doi, doi)) stop(doi, " is not a Zenodo version DOI (concept DOI? Zenodo says ", record$doi, ")", call. = FALSE)
  if (identical(record$conceptdoi, doi)) stop(doi, " is the concept DOI; use the version DOI of the release", call. = FALSE)
  version <- record$metadata$version %||% ""
  if (!identical(version, paste0("run-", run_id))) {
    stop(doi, " archives release ", version, ", not run-", run_id, call. = FALSE)
  }
  invisible(TRUE)
}

# The run record's files of LOD-AM/analyses: results, code (not the MaRDI plans) and query.
run_files <- function(record_file) {
  q <- tempfile(fileext = ".rq")
  writeLines(c(
    "PREFIX prov: <http://www.w3.org/ns/prov#>",
    "PREFIX dcterms: <http://purl.org/dc/terms/>",
    "SELECT DISTINCT ?record ?file WHERE {",
    "  { ?record a prov:Activity ; prov:generated ?file }",
    "  UNION { ?record a prov:Activity ; prov:qualifiedAssociation/prov:hadPlan ?file }",
    "  UNION { ?record a prov:Activity ; prov:used/dcterms:source ?file }",
    "  FILTER(STRSTARTS(STR(?file), \"https://github.com/LOD-AM/analyses/blob/\"))",
    "} ORDER BY ?file"), q)
  res <- sparql(q, record_file)
  if (length(unique(res$record)) != 1) stop(record_file, " must describe exactly one run", call. = FALSE)
  res
}

write_archive_link <- function(run_id, doi, dir = "runs", check = TRUE) {
  run_id <- tolower(run_id)
  if (!grepl("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", run_id)) stop("not a run uuid: ", run_id, call. = FALSE)
  doi <- sub("^https://doi[.]org/", "", doi)
  if (!grepl("^10[.]5281/zenodo[.][0-9]+$", doi)) stop("not a Zenodo DOI: ", doi, call. = FALSE)
  record_file <- list.files(dir, pattern = paste0("-", run_id, "[.]ttl$"), full.names = TRUE)
  if (length(record_file) != 1) stop("no single run record for ", run_id, " in ", dir, call. = FALSE)
  out <- sub("[.]ttl$", ".archive.ttl", record_file)
  if (file.exists(out)) stop(out, " exists already; archive links are never changed", call. = FALSE)
  if (check) check_archive_doi(doi, run_id)
  files <- run_files(record_file)$file
  doi_iri <- paste0("<https://doi.org/", doi, ">")
  writeLines(c(
    "@prefix prov:      <http://www.w3.org/ns/prov#> .",
    "@prefix dcterms:   <http://purl.org/dc/terms/> .",
    "@prefix rdfs:      <http://www.w3.org/2000/01/rdf-schema#> .",
    "",
    sprintf("# Zenodo archive of run %s (release run-%s), written by scripts/link_archive.R.", run_id, run_id),
    paste0("<", files, "> dcterms:isPartOf ", doi_iri, " ."),
    paste0(doi_iri, " a prov:Entity ;"),
    paste0("    rdfs:label \"LOD-AM analyses, run ", run_id, "\"@en .")
  ), out, useBytes = TRUE)
  out
}
