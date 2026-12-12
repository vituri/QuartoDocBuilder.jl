"""
    square_wave(x, n)

Approximate a square wave with `n` odd harmonics.
"""
function square_wave(x, n)
    terms = (sin(k * x) / k for k in 1:2:2n-1)
    return (4 / π) * sum(terms)
end
