#include "tree_sitter/parser.h"
const TSLanguage *tree_sitter_javascript(void);
const void *swift_tree_sitter_javascript(void) {
    return (const void *)tree_sitter_javascript();
}
