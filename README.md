# QuartoDocBuilder.jl

Turn Julia docstrings, a README and tutorials into a searchable Quarto website. Start with one function call and customize the result in Julia or TOML.

## Build your first site

Install the [Quarto CLI](https://quarto.org/docs/get-started/). From your Julia
package directory, create a documentation environment.

```julia
using Pkg
Pkg.activate("docs")
Pkg.develop(path=".")
Pkg.add(url="https://github.com/vituri/QuartoDocBuilder.jl")
```

Save these two lines in `docs/make.jl`, replacing `MyPackage` with your module.

```julia
using MyPackage, QuartoDocBuilder
quarto_build_site(MyPackage; root=dirname(@__DIR__), render=true)
```

Run `julia --project=docs docs/make.jl` to produce `docs/site/index.html`.
Use `quarto preview docs` to browse locally. Omit `render=true` when a separate
CI step runs `quarto render docs`.

## What readers get

- An editable homepage, light and dark themes, keyboard search with `/` and a reading mode.
- An API index with live filtering, grouped navigation and links to Julia source.
- Tutorials and guides with breadcrumbs, copyable code, previous and next links.
- Release notes from `NEWS.md` and optional version switching on GitHub Pages.

## Make it yours

Put Quarto pages under `docs/tutorials/` or `docs/guides/` for automatic
navigation. Use `pages` to choose an explicit reading order. For example, with
`docs/intro.qmd` and `docs/examples.qmd` in place, try the following.

```julia
quarto_build_site(MyPackage;
    pages=["Introduction" => "intro.qmd", "Examples" => "examples.qmd"],
    exports_only=true,
    checkdocs=:exports,
    strict=true,
    quarto=Dict("format" => Dict("html" => Dict("code-fold" => true))),
    render=true,
)
```

A `QuartoConfig` accepts the same site options. You can also reuse selected
Documenter Markdown pages, run Documenter doctests and link packages through
`objects.inv`. Check the generated `docs/_quarto.yml` into version control if
useful. Put lasting changes in the build configuration.

## Design a homepage

The homepage starts from your README. To put a plot or a runnable example
next to the introduction, save a Quarto snippet in `docs/_preview.qmd`.

```julia
quarto_build_site(MyPackage;
    home=HomeConfig(
        headline="Explore signals in Julia",
        preview="_preview.qmd",
        links=[HomeLink("API reference", "reference.qmd", "Find a function.")],
    ),
    render=true,
)
```

Set `body="_home.qmd"` inside `HomeConfig` to replace the README below the
introduction. Editing `docs/index.qmd` directly takes ownership of the page
and stops automatic updates. Keep your edits in the snippets to continue
using the generator.

## Documentation

Explore the [feature showcase](https://vituri.github.io/QuartoDocBuilder.jl/stable/showcase.html),
compare [QuartoDocBuilder and Documenter](https://vituri.github.io/QuartoDocBuilder.jl/stable/compare.html),
read the [guides and API reference](https://vituri.github.io/QuartoDocBuilder.jl/)
or browse [the build script for this site](https://github.com/vituri/QuartoDocBuilder.jl/blob/main/docs/make.jl).
