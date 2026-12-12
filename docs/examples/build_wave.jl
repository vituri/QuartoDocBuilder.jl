using QuartoDocBuilder
include("square_wave.jl")

# Sample in Julia so a static site needs no running kernel. Each path starts
# and ends on the axis. Its fill closes along that axis.
function wave_path(n)
    points = (string(i, ',', round(Int, 78 - 52 * square_wave(π * i / 112, n))) for i in 0:448)
    """<path id="wave-$n" d="M$(join(points, ' '))"/>"""
end

function write_wave(dir)
    source = read(joinpath(@__DIR__, "square_wave.jl"), String)
    doc = strip(only(quarto_doc(square_wave)))
    curves = join(wave_path.(1:12), '\n')
    write(joinpath(dir, "_wave.qmd"), """
::: {.panel-tabset .wave}

## Preview

$doc

```{=html}
<svg viewBox="0 0 490 184" role="img" aria-labelledby="wave-title wave-desc">
  <title id="wave-title">Fourier approximation of a square wave</title>
  <desc id="wave-desc">The solid sum follows the dashed target. More terms sharpen each jump, with some overshoot near the edges.</desc>
  <defs>$curves</defs>
  <g transform="translate(26,0)">
    <path class="grid-lines" d="M0 26H448M0 78H448M0 130H448M0 8V149M112 8V149M224 8V149M336 8V149M448 8V149"/>
    <path class="target" d="M0 26H112V130H224V26H336V130H448"/>
    <use class="sum" href="#wave-5"/>
    <g text-anchor="middle">
      <text x="0" y="171">−2π</text><text x="112" y="171">−π</text>
      <text x="224" y="171">0</text><text x="336" y="171">π</text>
      <text x="448" y="171">2π</text>
    </g>
    <g text-anchor="end">
      <text x="-9" y="31">1</text><text x="-9" y="83">0</text><text x="-9" y="135">−1</text>
    </g>
  </g>
</svg>
<div class="wave-control">
  <label for="harmonics">Harmonics</label>
  <input type="range" min="1" max="12" value="5" id="harmonics">
  <output for="harmonics">5</output>
</div>
<script>
  const slider = document.querySelector('#harmonics');
  function showWave() {
    document.querySelector('.wave .sum').setAttribute('href', '#wave-' + slider.value);
    document.querySelector('.wave output').value = slider.value;
  }
  slider.addEventListener('input', showWave);
  showWave();
</script>
```

## Julia source

```julia
$(chomp(source))
```

[How this example is built](how-to/homepage.qmd)

:::
""")
end
