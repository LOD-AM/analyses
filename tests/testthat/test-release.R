test_that("a file with the wrong sha256 stops the run and is removed", {
  f <- tempfile(); writeLines("x", f)
  expect_error(check_sha256(f, strrep("0", 64), "test file"), "sha256")
  expect_false(file.exists(f))
})

test_that("a matching file passes", {
  f <- tempfile(); writeLines("x", f)
  expect_silent(check_sha256(f, digest::digest(file = f, algo = "sha256")))
})

test_that("release.yml needs a Zenodo version DOI and a 64-hex manifest hash", {
  good <- list(version = "0.2.1", doi = "10.5281/zenodo.24469235", manifest_sha256 = strrep("a", 64), source = "https://x",
               base_iri = "https://w3id.org/lod-am/id/", knowledge_graph = strrep("b", 40))
  write <- function(cfg) { p <- tempfile(fileext = ".yml"); yaml::write_yaml(cfg, p); p }
  expect_equal(read_release_config(write(good))$version, "0.2.1")
  expect_error(read_release_config(write(modifyList(good, list(doi = "10.1234/x")))), "Zenodo")
  expect_error(read_release_config(write(modifyList(good, list(manifest_sha256 = "abc")))), "64 hex")
  expect_error(read_release_config(write(good[-2])), "doi")
  expect_error(read_release_config(write(modifyList(good, list(base_iri = "https://example.org/id/")))), "base_iri")
  expect_error(read_release_config(write(good[setdiff(names(good), "base_iri")])), "base_iri")
  expect_error(read_release_config(write(modifyList(good, list(knowledge_graph = "e5e26ae")))), "full commit")
})

test_that("previous releases are read with the pinned one and checked the same way", {
  write <- function(cfg) { p <- tempfile(fileext = ".yml"); yaml::write_yaml(cfg, p); p }
  old <- list(version = "0.2.1", doi = "10.5281/zenodo.24469235", manifest_sha256 = strrep("a", 64), source = "https://x",
              base_iri = "https://lod-am.net/id/", knowledge_graph = strrep("b", 40))
  new <- modifyList(old, list(version = "0.3.0", doi = "10.5281/zenodo.1", base_iri = "https://w3id.org/lod-am/id/"))
  all <- read_release_configs(write(c(new, list(previous = list(old)))))
  expect_equal(vapply(all, `[[`, character(1), "version"), c("0.3.0", "0.2.1"))
  expect_equal(read_release_config(write(c(new, list(previous = list(old)))))$version, "0.3.0")
  expect_error(read_release_configs(write(c(new, list(previous = list(new))))), "twice")
  expect_error(read_release_configs(write(c(new, list(previous = list(old[-1]))))), "version")
})

test_that("the pinned release.yml is valid", {
  expect_silent(read_release_config(file.path(root, "release.yml")))
})
