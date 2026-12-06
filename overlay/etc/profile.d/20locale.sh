# Alpine locale configuration
# Merged from system default and user overlay

# Use C.UTF-8 for musl libc (native support, no external locales needed)
export LANG=C.UTF-8
export CHARSET=UTF-8

# Use C for collation (sorting) - faster and standard behavior
export LC_COLLATE=C

# Ensure 'less' displays UTF-8 correctly
export LESSCHARSET=utf-8
