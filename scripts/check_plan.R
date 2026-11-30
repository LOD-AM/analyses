#!/usr/bin/env Rscript
# For scripts/check_runs.sh: groups run records by the release they name (prov:wasDerivedFrom
# <https://doi.org/<release DOI>>), fetches each release (checked against its manifest) and prints
# one block per release:
#   release <version> <knowledge-graph commit>
#   record <path>      (one line per run record)
#   data <path>        (one line per data file of the release)
# A record that names no release of release.yml (the pinned one or `previous:`) stops the check.
# Usage: Rscript scripts/check_plan.R <run.ttl> ...
for (f in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(f)
records <- commandArgs(trailingOnly = TRUE)
if (length(records) == 0) stop("usage: Rscript scripts/check_plan.R <run.ttl> ...", call. = FALSE)
releases <- read_release_configs()
dois <- vapply(releases, `[[`, character(1), "doi")

release_of <- function(path) {
  text <- paste(readLines(path, warn = FALSE), collapse = "\n")
  hit <- regmatches(text, gregexpr("prov:wasDerivedFrom <https://doi[.]org/(10[.]5281/zenodo[.][0-9]+)>", text))[[1]]
  doi <- unique(sub(".*<https://doi[.]org/(.*)>$", "\\1", hit))
  if (length(doi) != 1) stop(path, ": names ", length(doi), " releases (prov:wasDerivedFrom), expected 1", call. = FALSE)
  if (!doi %in% dois) stop(path, ": release ", doi, " is not in release.yml (pinned or previous:)", call. = FALSE)
  doi
}

# The archive links (runs/<name>-<uuid>.archive.ttl) name no release: they go with the record of their run.
is_archive <- grepl("[.]archive[.]ttl$", records)
of <- character(length(records))
of[!is_archive] <- vapply(records[!is_archive], release_of, character(1))
for (i in which(is_archive)) {
  main <- sub("[.]archive[.]ttl$", ".ttl", records[[i]])
  if (!file.exists(main)) stop(records[[i]], ": the run record ", main, " is missing", call. = FALSE)
  of[[i]] <- release_of(main)
}

for (r in releases) {
  mine <- records[of == r$doi]
  if (length(mine) == 0) next
  cat("release", r$version, r$knowledge_graph, "\n")
  cat(paste("record", mine), sep = "\n")
  cat(paste("data", fetch_release(r)), sep = "\n")
}
