---
title: "A Documenter page in Quarto"
repo-actions: false
---

This page starts as [Markdown in the repository](https://github.com/vituri/QuartoDocBuilder.jl/blob/main/docs/src/selectors.md).
The build imports it alongside a native Quarto page. Open the second tab to
compare the exact Documenter syntax with the result.

::: {.panel-tabset}

## Rendered manual

Use [`ReferenceGroup`](@ref) to organize the index. A selector
can add every function whose name starts with the same prefix.

```@docs
starts_with
```

### In this manual

```@contents
```

## Markdown source

````markdown
Use [`ReferenceGroup`](@ref) to organize the index. A selector
can add every function whose name starts with the same prefix.

```@docs
starts_with
```

### In this manual

```@contents
```
````

:::

## Add this page to your build

Save the Markdown under `docs/src/selectors.md` and the first example under
`docs/showcase.qmd`. Keep `docs/recipes.qmd` alongside it to share a sidebar with the imported manual.

```julia
pages = [
    "Feature showcase" => "showcase.qmd",
    "Illustrate a workflow" => "recipes.qmd",
    "Imported manual" => "selectors.md",
]
```

To adapt this example, replace the names in `@docs` and `@ref` with your own
bindings. Read the [manual import guide](../how-to/import-manual.qmd)
for `@autodocs`, `@index`, executable examples and doctests.
