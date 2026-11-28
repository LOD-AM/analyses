#!/usr/bin/env Rscript
# After the GitHub release of tag run-<uuid> and Zenodo's version DOI:
#   Rscript scripts/link_archive.R <run uuid> <DOI>      e.g. ... 6297f675-… 10.5281/zenodo.24636591
# writes runs/<name>-<uuid>.archive.ttl (checks with Zenodo that it is this run's version DOI).
for (f in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(f)
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2) stop("usage: Rscript scripts/link_archive.R <run uuid> <DOI>", call. = FALSE)
message("wrote ", write_archive_link(args[[1]], args[[2]]))
