using QuartoDocBuilder

# Build the example from the same export list and groups as the real index.
function write_report(dir, config)
    mod = config.module_name
    coverage = documentation_coverage(mod)
    groups = group_objects(mod, config.reference)
    counts = [count(in(names(mod)), members) for (_, members) in groups]
    open(joinpath(dir, "_report.qmd"), "w") do io
        println(io, "**$(coverage.documented) of $(coverage.total) exported names** have docstrings. ",
                "The index also includes the module itself. Choose a group to open it in the API.\n")
        println(io, "::: {.api-chart}\n")
        for ((group, _), n) in zip(groups, counts)
            slug = strip(replace(lowercase(group.title), r"[^\p{L}\p{N}]+"=>"-"), '-')
            width = round(Int, 100 * n / maximum(counts))
            println(io, "[$(group.title)](reference.qmd#sec-$slug) ",
                    "[]{.bar style=\"--size: $width%\"} **$n**\n")
        end
        println(io, ":::")
    end
end
