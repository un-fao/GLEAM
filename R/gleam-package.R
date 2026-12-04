#' @keywords internal
"_PACKAGE"

# cli::cli_abort() signals errors through rlang::abort(), but cli lists rlang
# only under Suggests. Importing it makes sure rlang is installed with gleam,
# so input-validation errors are shown instead of "no package called 'rlang'".
#' @importFrom rlang abort
NULL
