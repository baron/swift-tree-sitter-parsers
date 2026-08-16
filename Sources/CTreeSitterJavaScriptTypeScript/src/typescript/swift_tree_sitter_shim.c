#include "tree_sitter/parser.h"
const TSLanguage *tree_sitter_typescript(void);
const void *swift_tree_sitter_typescript(void) {
    return (const void *)tree_sitter_typescript();
}
